#include "heap.h"

#ifdef FEN_PROFILE_HEAP
uint64_t fen_profile_allocations, fen_profile_collections, fen_profile_collection_ns;
extern uint64_t fen_profile_clock_ns(void);
#endif

void fen_heap_init(fen_heap *heap, fen_object *storage, size_t capacity) {
    *heap = (fen_heap){
#ifdef FEN_MEM_RC
        .bump = (uint8_t *)storage,
        .bump_end = (uint8_t *)(storage + capacity),
#endif
        .storage = storage,
        .capacity = capacity,
    };
}

#ifndef FEN_MEM_RC
static void mark(fen_object **pending, fen_object *obj) {
    if (obj && obj->live != FEN_IMAGE_OBJECT && !obj->marked) {
        obj->marked = 1;
        if (obj->pointer_mask) {
            obj->next = *pending;
            *pending = obj;
        }
    }
}

static void mark_frames(fen_object **pending, fen_roots *frame) {
    for (; frame; frame = frame->previous) {
        for (size_t i = 0; i < frame->count; ++i)
            mark(pending, frame->slots[i]);
    }
}
#endif

void fen_heap_collect(fen_heap *heap) {
#ifdef FEN_MEM_RC
    (void)heap;
    return;
#else
#ifdef FEN_PROFILE_HEAP
    uint64_t start = fen_profile_clock_ns();
    ++fen_profile_collections;
#endif
    fen_object *pending = NULL;
    mark_frames(&pending, heap->roots);
    for (fen_parked_roots *task = heap->parked; task; task = task->next)
        mark_frames(&pending, task->frames);
    while (pending) {
        fen_object *obj = pending;
        pending = obj->next;
        for (unsigned mask = obj->pointer_mask; mask; mask &= mask - 1) {
            unsigned field = (unsigned)__builtin_ctz(mask);
            mark(&pending, (fen_object *)obj->fields[field]);
        }
    }
    heap->free_list = NULL;
    /* A dead suffix becomes contiguous allocation space. Only holes below
     * the last surviving object need free-list links. */
    while (heap->used && !heap->storage[heap->used - 1].marked) {
        heap->storage[--heap->used].live = 0;
    }
    for (size_t i = heap->used; i > 0; --i) {
        fen_object *slot = &heap->storage[i - 1];
        if (slot->marked) {
            slot->marked = 0;
            slot->next = NULL;
        } else {
            slot->live = 0;
            slot->next = heap->free_list;
            heap->free_list = slot;
        }
    }
#ifdef FEN_PROFILE_HEAP
    fen_profile_collection_ns += fen_profile_clock_ns() - start;
#endif
#endif
}

static inline fen_object *take_slot(fen_heap *heap) {
#ifndef FEN_MEM_RC
    if (heap->used == heap->capacity && !heap->free_list) fen_heap_collect(heap);
#endif
    fen_object *slot;
#ifdef FEN_MEM_RC
    if (heap->free_lists[3]) {
        slot = heap->free_lists[3];
        heap->free_lists[3] = slot->next;
    } else if (heap->bump + 72u <= heap->bump_end) {
        slot = (fen_object *)heap->bump;
        heap->bump += 72u;
    } else {
        return NULL;
    }
    fen_obj_set_flags(slot, 3, 1);
    ++heap->live_count;
#else
    if (heap->free_list) {
        slot = heap->free_list;
        heap->free_list = slot->next;
    } else if (heap->used < heap->capacity) {
        slot = &heap->storage[heap->used++];
    } else {
        return NULL;
    }
#endif
#ifdef FEN_PROFILE_HEAP
    ++fen_profile_allocations;
#endif
    return slot;
}

fen_object *fen_heap_alloc_full(fen_heap *heap, uint32_t tag, uint8_t pointer_mask) {
    if ((fen_tag_t)tag != tag) return NULL;
    fen_object *slot = take_slot(heap);
    if (!slot) return NULL;
#ifdef FEN_MEM_RC
    slot->rc = 1;
    slot->tag = (uint16_t)tag;
    slot->pointer_mask = pointer_mask;
#else
    slot->next = NULL;
    slot->tag = tag;
    slot->pointer_mask = pointer_mask;
    slot->live = 1;
    slot->marked = 0;
#endif
    return slot;
}

fen_object *fen_heap_alloc(fen_heap *heap, uint32_t tag, uint8_t pointer_mask) {
    if ((fen_tag_t)tag != tag) return NULL;
    fen_object *slot = take_slot(heap);
    if (!slot) return NULL;
#ifdef FEN_MEM_RC
    *slot = (fen_object){.rc = 1, .tag = (uint16_t)tag, .pointer_mask = pointer_mask, .live = (3u | 4u)};
#else
    *slot = (fen_object){.tag = tag, .pointer_mask = pointer_mask, .live = 1};
#endif
    return slot;
}

#ifdef FEN_MEM_RC
void fen_heap_drop_slow(fen_heap *heap, fen_object *root) {
    fen_object *stack[256];
    size_t sp = 0;
    stack[sp++] = root;
    while (sp > 0) {
        fen_object *obj = stack[--sp];
        if (heap->on_free) heap->on_free(obj);
        uint8_t sc = fen_obj_sc(obj);
        unsigned mask = obj->pointer_mask;
        for (; mask; mask &= mask - 1) {
            unsigned field = (unsigned)__builtin_ctz(mask);
            fen_object *child = (fen_object *)obj->fields[field];
            if (child && child->rc && --child->rc == 0) {
                if (sp < 256) stack[sp++] = child;
                else fen_heap_drop_slow(heap, child);
            }
        }
        --heap->live_count;
        obj->next = heap->free_lists[sc];
        heap->free_lists[sc] = obj;
    }
}

fen_object *fen_heap_reuse_or_drop(fen_heap *heap, fen_object *obj, uint8_t keep_mask) {
    if (!obj) return NULL;
    if (obj->rc == 1) {
        unsigned drop_mask = obj->pointer_mask & (unsigned)~keep_mask;
        for (; drop_mask; drop_mask &= drop_mask - 1) {
            unsigned field = (unsigned)__builtin_ctz(drop_mask);
            fen_object *child = (fen_object *)obj->fields[field];
            if (child && child->rc && --child->rc == 0)
                fen_heap_drop_slow(heap, child);
        }
        return obj;
    }
    if (obj->rc && --obj->rc == 0) fen_heap_drop_slow(heap, obj);
    return NULL;
}

fen_object *fen_heap_split_reuse(fen_heap *heap, fen_object *obj, uint8_t used_mask) {
    if (!obj || !obj->rc) return NULL;
    if (obj->rc == 1) {
        unsigned drop_mask = obj->pointer_mask & (unsigned)~used_mask;
        for (; drop_mask; drop_mask &= drop_mask - 1) {
            unsigned field = (unsigned)__builtin_ctz(drop_mask);
            fen_object *child = (fen_object *)obj->fields[field];
            if (child && child->rc && --child->rc == 0)
                fen_heap_drop_slow(heap, child);
        }
        obj->pointer_mask = 0;
        return obj;
    }
    unsigned dup_mask = obj->pointer_mask & (unsigned)used_mask;
    for (; dup_mask; dup_mask &= dup_mask - 1) {
        unsigned field = (unsigned)__builtin_ctz(dup_mask);
        fen_object *child = (fen_object *)obj->fields[field];
        if (child && child->rc) ++child->rc;
    }
    if (--obj->rc == 0) fen_heap_drop_slow(heap, obj);
    return NULL;
}

void fen_heap_split_drop(fen_heap *heap, fen_object *obj, uint8_t used_mask) {
    if (!obj || !obj->rc) return;
    if (obj->rc == 1) {
        if (heap->on_free) heap->on_free(obj);
        unsigned drop_mask = obj->pointer_mask & (unsigned)~used_mask;
        for (; drop_mask; drop_mask &= drop_mask - 1) {
            unsigned field = (unsigned)__builtin_ctz(drop_mask);
            fen_object *child = (fen_object *)obj->fields[field];
            if (child && child->rc && --child->rc == 0)
                fen_heap_drop_slow(heap, child);
        }
        uint8_t sc = fen_obj_sc(obj);
        --heap->live_count;
        obj->next = heap->free_lists[sc];
        heap->free_lists[sc] = obj;
        return;
    }
    unsigned dup_mask = obj->pointer_mask & (unsigned)used_mask;
    for (; dup_mask; dup_mask &= dup_mask - 1) {
        unsigned field = (unsigned)__builtin_ctz(dup_mask);
        fen_object *child = (fen_object *)obj->fields[field];
        if (child && child->rc) ++child->rc;
    }
    if (--obj->rc == 0) fen_heap_drop_slow(heap, obj);
}
#endif
