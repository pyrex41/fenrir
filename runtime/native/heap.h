#ifndef FENRIR_NATIVE_HEAP_H
#define FENRIR_NATIVE_HEAP_H

#include <stddef.h>
#include <stdint.h>

/* Small fixed-layout objects. Only fields selected by pointer_mask are
 * references into this heap. A zero reference denotes no object. */
#ifdef FEN_MEM_RC
typedef struct fen_object {
    union {
        struct fen_object *next;
        uint64_t rc; /* 0 = immortal static image literal (FEN_IMAGE_OBJECT), >= 1 = heap RC */
    };
    uint32_t tag;
    uint8_t pointer_mask;
    uint8_t size_class; /* 0=32B(2f), 1=48B(4f), 2=64B(6f), 3=80B(8f) */
    uint8_t live;
    uint8_t marked;
    uintptr_t fields[8];
} fen_object;

enum { FEN_IMAGE_OBJECT = 2 };
_Static_assert(sizeof(fen_object) == 80 &&
               offsetof(fen_object, rc) == 0 &&
               offsetof(fen_object, tag) == 8 &&
               offsetof(fen_object, pointer_mask) == 12 &&
               offsetof(fen_object, size_class) == 13 &&
               offsetof(fen_object, live) == 14 &&
               offsetof(fen_object, fields) == 16,
               "ARM64 RC header-first object layout");

static inline size_t fen_size_class_bytes(uint8_t sc) { return 32u + (size_t)sc * 16u; }
static inline unsigned fen_size_class_fields(uint8_t sc) { return 2u + (unsigned)sc * 2u; }
#else
typedef struct fen_object {
    uintptr_t fields[8];
    union {
        struct fen_object *next;
        uint64_t rc; /* 0 = immortal static image literal (FEN_IMAGE_OBJECT), >= 1 = heap RC */
    };
    uint32_t tag;
    uint8_t pointer_mask;
    uint8_t live;
    uint8_t marked;
} fen_object;

enum { FEN_IMAGE_OBJECT = 2 };
_Static_assert(sizeof(fen_object) == 80 && offsetof(fen_object, tag) == 72 &&
               offsetof(fen_object, live) == 77, "ARM64 literal object layout");
#endif

/* Caller-owned root frames. Link frames before allocating; keep each frame
 * and its slots valid until unlinked. The scheduler must include suspended
 * tasks' roots and the host must pin retained objects across callbacks. */
typedef struct fen_roots {
    struct fen_roots *previous;
    fen_object **slots;
    size_t count;
} fen_roots;

/* A suspended task owns this node until its stack is active again. */
typedef struct fen_parked_roots {
    fen_roots *frames;
    struct fen_parked_roots *next;
} fen_parked_roots;

void fen_enter(fen_roots *frame, fen_object **slots, size_t count);
void fen_leave(void);
void fen_pin_roots(fen_parked_roots *node, fen_roots *frames);
void fen_unpin_roots(fen_parked_roots *node);
void fen_park_roots(fen_parked_roots *task);
void fen_resume_roots(fen_parked_roots *task);

typedef struct {
#ifdef FEN_MEM_RC
    fen_object *free_lists[4];
    uint8_t *bump;
    uint8_t *bump_end;
    size_t live_count;
    void (*on_free)(fen_object *);
#endif
    fen_object *storage;
    size_t capacity;
    size_t used; /* Slots below used are initialized and may contain holes. */
#ifndef FEN_MEM_RC
    fen_object *free_list;
#endif
    fen_roots *roots;
    fen_parked_roots *parked;
} fen_heap;

#ifdef FEN_MEM_RC
_Static_assert(offsetof(fen_heap, free_lists) == 0 &&
               offsetof(fen_heap, bump) == 32 &&
               offsetof(fen_heap, bump_end) == 40 &&
               offsetof(fen_heap, live_count) == 48 &&
               offsetof(fen_heap, on_free) == 56,
               "ARM64 RC inline heap layout");
extern fen_heap fen_managed_heap;
#endif

void fen_heap_init(fen_heap *heap, fen_object *storage, size_t capacity);
void fen_heap_collect(fen_heap *heap);
#ifdef FEN_MEM_RC
void fen_heap_drop_slow(fen_heap *heap, fen_object *root);
fen_object *fen_heap_reuse_or_drop(fen_heap *heap, fen_object *obj, uint8_t keep_mask);
fen_object *fen_heap_split_reuse(fen_heap *heap, fen_object *obj, uint8_t used_mask);
void fen_heap_split_drop(fen_heap *heap, fen_object *obj, uint8_t used_mask);
void fen_dup(fen_object *obj);
void fen_drop(fen_object *obj);
void fen_drop_slow(fen_object *obj);
fen_object *fen_reuse_or_drop(fen_object *obj, unsigned keep_mask);
fen_object *fen_split_reuse(fen_object *obj, unsigned used_mask);
void fen_split_drop(fen_object *obj, unsigned used_mask);
void fen_heap_set_on_free(void (*fn)(fen_object *));
size_t fen_live_objects(void);
#endif
/* Payload is uninitialized. Before allocation or publication, initialize every
 * field that tracing or any consumer (including equality) can inspect. */
fen_object *fen_heap_alloc_full(fen_heap *heap, uint32_t tag, uint8_t pointer_mask);
/* Returns NULL on exhaustion after collection. All fields are zero on return. */
fen_object *fen_heap_alloc(fen_heap *heap, uint32_t tag, uint8_t pointer_mask);

#endif
