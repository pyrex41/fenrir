/* App 3 C reference: identical multi-pass AST optimizer & bytecode compiler.
 * Compile with -DUSE_ARENA for bump-arena allocation (reset per tree),
 * or without it for standard malloc/free recursive AST management. */
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef enum {
    E_LIT, E_VAR, E_NEG, E_ADD, E_SUB, E_MUL, E_IFZ, E_LET
} expr_tag_t;

typedef struct expr {
    expr_tag_t tag;
    int64_t val; /* Lit value, Var id, or Let id */
    struct expr *a;
    struct expr *b;
    struct expr *c;
} expr_t;

typedef struct env {
    int64_t id;
    int64_t val;
    const struct env *next;
} env_t;

static uint64_t total_allocs = 0;

#ifdef USE_ARENA
#define ARENA_CAP (1u << 20)
static expr_t arena_buf[ARENA_CAP];
static size_t arena_top = 0;

static void arena_reset(void) { arena_top = 0; }
static expr_t *alloc_expr(expr_tag_t tag, int64_t val, expr_t *a, expr_t *b, expr_t *c) {
    ++total_allocs;
    if (arena_top >= ARENA_CAP) { fprintf(stderr, "arena OOM\n"); exit(1); }
    expr_t *e = &arena_buf[arena_top++];
    *e = (expr_t){tag, val, a, b, c};
    return e;
}
static void free_expr(expr_t *e) { (void)e; }
#else
static void arena_reset(void) {}
static expr_t *alloc_expr(expr_tag_t tag, int64_t val, expr_t *a, expr_t *b, expr_t *c) {
    ++total_allocs;
    expr_t *e = (expr_t *)malloc(sizeof *e);
    if (!e) { fprintf(stderr, "malloc OOM\n"); exit(1); }
    *e = (expr_t){tag, val, a, b, c};
    return e;
}
static void free_expr(expr_t *e) {
    if (!e) return;
    free_expr(e->a);
    free_expr(e->b);
    free_expr(e->c);
    free(e);
}
#endif

static int64_t clamp_mod(int64_t x) {
    return x % 1000003;
}

static int env_has(const env_t *env, int64_t id) {
    for (; env; env = env->next) if (env->id == id) return 1;
    return 0;
}

static int64_t env_get(const env_t *env, int64_t id) {
    for (; env; env = env->next) if (env->id == id) return env->val;
    return 0;
}

static int check_expr(const expr_t *e, const env_t *env) {
    switch (e->tag) {
        case E_LIT: return 1;
        case E_VAR: return env_has(env, e->val);
        case E_NEG: return check_expr(e->a, env);
        case E_ADD:
        case E_SUB:
        case E_MUL: return check_expr(e->a, env) && check_expr(e->b, env);
        case E_IFZ: return check_expr(e->a, env) && check_expr(e->b, env) && check_expr(e->c, env);
        case E_LET: {
            if (!check_expr(e->a, env)) return 0;
            env_t next = {e->val, 0, env};
            return check_expr(e->b, &next);
        }
    }
    return 0;
}

static int64_t count_nodes(const expr_t *e) {
    switch (e->tag) {
        case E_LIT:
        case E_VAR: return 1;
        case E_NEG: return 1 + count_nodes(e->a);
        case E_ADD:
        case E_SUB:
        case E_MUL: return 1 + count_nodes(e->a) + count_nodes(e->b);
        case E_IFZ: return 1 + count_nodes(e->a) + count_nodes(e->b) + count_nodes(e->c);
        case E_LET: return 1 + count_nodes(e->a) + count_nodes(e->b);
    }
    return 0;
}

static int uses_var(const expr_t *e, int64_t target) {
    switch (e->tag) {
        case E_LIT: return 0;
        case E_VAR: return e->val == target;
        case E_NEG: return uses_var(e->a, target);
        case E_ADD:
        case E_SUB:
        case E_MUL: return uses_var(e->a, target) || uses_var(e->b, target);
        case E_IFZ: return uses_var(e->a, target) || uses_var(e->b, target) || uses_var(e->c, target);
        case E_LET:
            if (uses_var(e->a, target)) return 1;
            return e->val == target ? 0 : uses_var(e->b, target);
    }
    return 0;
}

static int64_t eval_expr(const expr_t *e, const env_t *env) {
    switch (e->tag) {
        case E_LIT: return clamp_mod(e->val);
        case E_VAR: return env_get(env, e->val);
        case E_NEG: return clamp_mod(-eval_expr(e->a, env));
        case E_ADD: return clamp_mod(eval_expr(e->a, env) + eval_expr(e->b, env));
        case E_SUB: return clamp_mod(eval_expr(e->a, env) - eval_expr(e->b, env));
        case E_MUL: return clamp_mod(eval_expr(e->a, env) * eval_expr(e->b, env));
        case E_IFZ: return eval_expr(e->a, env) == 0 ? eval_expr(e->b, env) : eval_expr(e->c, env);
        case E_LET: {
            int64_t v = eval_expr(e->a, env);
            env_t next = {e->val, v, env};
            return eval_expr(e->b, &next);
        }
    }
    return 0;
}

/* Pass 2: opt_fold (consumes e) */
static expr_t *opt_fold(expr_t *e) {
    switch (e->tag) {
        case E_LIT:
            e->val = clamp_mod(e->val);
            return e;
        case E_VAR:
            return e;
        case E_NEG: {
            expr_t *a = opt_fold(e->a);
            e->a = NULL;
            free_expr(e);
            if (a->tag == E_LIT) {
                a->val = clamp_mod(-a->val);
                return a;
            }
            if (a->tag == E_NEG) {
                expr_t *inner = a->a;
                a->a = NULL;
                free_expr(a);
                return inner;
            }
            return alloc_expr(E_NEG, 0, a, NULL, NULL);
        }
        case E_ADD: {
            expr_t *a = opt_fold(e->a);
            expr_t *b = opt_fold(e->b);
            e->a = e->b = NULL;
            free_expr(e);
            if (a->tag == E_LIT && a->val == 0) { free_expr(a); return b; }
            if (a->tag == E_LIT && b->tag == E_LIT) {
                a->val = clamp_mod(a->val + b->val);
                free_expr(b);
                return a;
            }
            if (b->tag == E_LIT && b->val == 0) { free_expr(b); return a; }
            return alloc_expr(E_ADD, 0, a, b, NULL);
        }
        case E_SUB: {
            expr_t *a = opt_fold(e->a);
            expr_t *b = opt_fold(e->b);
            e->a = e->b = NULL;
            free_expr(e);
            if (b->tag == E_LIT && b->val == 0) { free_expr(b); return a; }
            if (a->tag == E_LIT && b->tag == E_LIT) {
                a->val = clamp_mod(a->val - b->val);
                free_expr(b);
                return a;
            }
            return alloc_expr(E_SUB, 0, a, b, NULL);
        }
        case E_MUL: {
            expr_t *a = opt_fold(e->a);
            expr_t *b = opt_fold(e->b);
            e->a = e->b = NULL;
            free_expr(e);
            if (a->tag == E_LIT && a->val == 0) { free_expr(b); return a; }
            if (a->tag == E_LIT && a->val == 1) { free_expr(a); return b; }
            if (a->tag == E_LIT && b->tag == E_LIT) {
                a->val = clamp_mod(a->val * b->val);
                free_expr(b);
                return a;
            }
            if (b->tag == E_LIT && b->val == 0) { free_expr(a); return b; }
            if (b->tag == E_LIT && b->val == 1) { free_expr(b); return a; }
            return alloc_expr(E_MUL, 0, a, b, NULL);
        }
        case E_IFZ: {
            expr_t *c = opt_fold(e->a);
            expr_t *t = e->b;
            expr_t *f = e->c;
            e->a = e->b = e->c = NULL;
            free_expr(e);
            if (c->tag == E_LIT) {
                int zero = (c->val == 0);
                free_expr(c);
                if (zero) { free_expr(f); return opt_fold(t); }
                else { free_expr(t); return opt_fold(f); }
            }
            return alloc_expr(E_IFZ, 0, c, opt_fold(t), opt_fold(f));
        }
        case E_LET: {
            e->a = opt_fold(e->a);
            e->b = opt_fold(e->b);
            return e;
        }
    }
    return e;
}

/* Pass 3: opt_inline (consumes e) */
static expr_t *subst_lit(expr_t *e, int64_t target, int64_t val) {
    switch (e->tag) {
        case E_LIT: return e;
        case E_VAR:
            if (e->val == target) { e->tag = E_LIT; e->val = val; }
            return e;
        case E_NEG:
            e->a = subst_lit(e->a, target, val);
            return e;
        case E_ADD:
        case E_SUB:
        case E_MUL:
            e->a = subst_lit(e->a, target, val);
            e->b = subst_lit(e->b, target, val);
            return e;
        case E_IFZ:
            e->a = subst_lit(e->a, target, val);
            e->b = subst_lit(e->b, target, val);
            e->c = subst_lit(e->c, target, val);
            return e;
        case E_LET:
            e->a = subst_lit(e->a, target, val);
            if (e->val != target) e->b = subst_lit(e->b, target, val);
            return e;
    }
    return e;
}

static expr_t *opt_inline(expr_t *e) {
    switch (e->tag) {
        case E_LIT:
        case E_VAR: return e;
        case E_NEG: e->a = opt_inline(e->a); return e;
        case E_ADD:
        case E_SUB:
        case E_MUL:
            e->a = opt_inline(e->a);
            e->b = opt_inline(e->b);
            return e;
        case E_IFZ:
            e->a = opt_inline(e->a);
            e->b = opt_inline(e->b);
            e->c = opt_inline(e->c);
            return e;
        case E_LET: {
            expr_t *r2 = opt_inline(e->a);
            expr_t *body = e->b;
            int64_t id = e->val;
            e->a = e->b = NULL;
            free_expr(e);
            if (r2->tag == E_LIT) {
                int64_t v = r2->val;
                free_expr(r2);
                return opt_inline(subst_lit(body, id, v));
            }
            return alloc_expr(E_LET, id, r2, opt_inline(body), NULL);
        }
    }
    return e;
}

/* Pass 4: opt_dce (consumes e) */
static expr_t *opt_dce(expr_t *e) {
    switch (e->tag) {
        case E_LIT:
        case E_VAR: return e;
        case E_NEG: e->a = opt_dce(e->a); return e;
        case E_ADD:
        case E_SUB:
        case E_MUL:
            e->a = opt_dce(e->a);
            e->b = opt_dce(e->b);
            return e;
        case E_IFZ:
            e->a = opt_dce(e->a);
            e->b = opt_dce(e->b);
            e->c = opt_dce(e->c);
            return e;
        case E_LET: {
            expr_t *b2 = opt_dce(e->b);
            if (uses_var(b2, e->val)) {
                e->a = opt_dce(e->a);
                e->b = b2;
                return e;
            }
            free_expr(e->a);
            e->a = e->b = NULL;
            free_expr(e);
            return b2;
        }
    }
    return e;
}

/* Pass 5: emit_bc */
static int64_t hash_step(int64_t h, int64_t op) {
    int64_t v = h * 131 + (op + 1000007);
    int64_t r = v % 1000000007;
    return r < 0 ? r + 1000000007 : r;
}

typedef struct { int64_t h, cnt; } bc_res_t;

static bc_res_t emit_bc(const expr_t *e, int64_t h, int64_t cnt) {
    switch (e->tag) {
        case E_LIT: return (bc_res_t){hash_step(hash_step(h, 1), e->val), cnt + 1};
        case E_VAR: return (bc_res_t){hash_step(hash_step(h, 2), e->val), cnt + 1};
        case E_NEG: {
            bc_res_t r = emit_bc(e->a, h, cnt);
            return (bc_res_t){hash_step(r.h, 3), r.cnt + 1};
        }
        case E_ADD: {
            bc_res_t r1 = emit_bc(e->a, h, cnt);
            bc_res_t r2 = emit_bc(e->b, r1.h, r1.cnt);
            return (bc_res_t){hash_step(r2.h, 4), r2.cnt + 1};
        }
        case E_SUB: {
            bc_res_t r1 = emit_bc(e->a, h, cnt);
            bc_res_t r2 = emit_bc(e->b, r1.h, r1.cnt);
            return (bc_res_t){hash_step(r2.h, 5), r2.cnt + 1};
        }
        case E_MUL: {
            bc_res_t r1 = emit_bc(e->a, h, cnt);
            bc_res_t r2 = emit_bc(e->b, r1.h, r1.cnt);
            return (bc_res_t){hash_step(r2.h, 6), r2.cnt + 1};
        }
        case E_IFZ: {
            bc_res_t r1 = emit_bc(e->a, h, cnt);
            bc_res_t r2 = emit_bc(e->b, hash_step(r1.h, 7), r1.cnt + 1);
            bc_res_t r3 = emit_bc(e->c, hash_step(r2.h, 8), r2.cnt + 1);
            return (bc_res_t){hash_step(r3.h, 9), r3.cnt + 1};
        }
        case E_LET: {
            bc_res_t r1 = emit_bc(e->a, h, cnt);
            bc_res_t r2 = emit_bc(e->b, hash_step(hash_step(r1.h, 10), e->val), r1.cnt + 1);
            return (bc_res_t){hash_step(r2.h, 11), r2.cnt + 1};
        }
    }
    return (bc_res_t){h, cnt};
}

/* Corpus generator (identical LCG) */
static int64_t next_rng(int64_t s) {
    int64_t v = s * 1103515245 + 12345;
    int64_t r = v % 2147483647;
    return r < 0 ? r + 2147483647 : r;
}

static int64_t mod_pos(int64_t x, int64_t m) {
    int64_t r = x % m;
    return r < 0 ? r + m : r;
}

static expr_t *gen_expr(int64_t depth, int64_t nvars, int64_t *seed) {
    int64_t s1 = next_rng(*seed);
    *seed = s1;
    if (depth <= 0) {
        if (nvars > 0 && mod_pos(s1, 3) == 0)
            return alloc_expr(E_VAR, mod_pos(s1, nvars), NULL, NULL, NULL);
        return alloc_expr(E_LIT, mod_pos(s1, 21) - 10, NULL, NULL, NULL);
    }
    int64_t tag = mod_pos(s1, 10);
    switch (tag) {
        case 0: return alloc_expr(E_NEG, 0, gen_expr(depth - 1, nvars, seed), NULL, NULL);
        case 1: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            expr_t *b = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_ADD, 0, a, b, NULL);
        }
        case 2: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            expr_t *b = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_SUB, 0, a, b, NULL);
        }
        case 3: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            expr_t *b = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_MUL, 0, a, b, NULL);
        }
        case 4: {
            expr_t *c = gen_expr(depth - 1, nvars, seed);
            expr_t *t = gen_expr(depth - 1, nvars, seed);
            expr_t *f = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_IFZ, 0, c, t, f);
        }
        case 5: {
            expr_t *r = gen_expr(depth - 1, nvars, seed);
            expr_t *b = gen_expr(depth - 1, nvars + 1, seed);
            return alloc_expr(E_LET, nvars, r, b, NULL);
        }
        case 6: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_ADD, 0, a, alloc_expr(E_LIT, 0, NULL, NULL, NULL), NULL);
        }
        case 7: {
            int64_t v = mod_pos(s1, 11) - 5;
            expr_t *b = gen_expr(depth - 1, nvars + 1, seed);
            return alloc_expr(E_LET, nvars, alloc_expr(E_LIT, v, NULL, NULL, NULL), b, NULL);
        }
        case 8: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_NEG, 0, alloc_expr(E_NEG, 0, a, NULL, NULL), NULL, NULL);
        }
        default: {
            expr_t *a = gen_expr(depth - 1, nvars, seed);
            expr_t *b = gen_expr(depth - 1, nvars, seed);
            return alloc_expr(E_MUL, 0, a, b, NULL);
        }
    }
}

typedef struct { int64_t orig, opt, bc, hash, ok; } compile_res_t;

static compile_res_t compile_one(int64_t depth, int64_t seed) {
    arena_reset();
    int64_t s = seed;
    expr_t *e0 = gen_expr(depth, 1, &s);
    env_t init_env = {0, 7, NULL};
    int ok = check_expr(e0, &init_env);
    int64_t n0 = count_nodes(e0);
    int64_t v0 = eval_expr(e0, &init_env);
    expr_t *e1 = opt_fold(e0);
    expr_t *e2 = opt_inline(e1);
    expr_t *e3 = opt_fold(e2);
    expr_t *e4 = opt_dce(e3);
    int64_t n1 = count_nodes(e4);
    int64_t v1 = eval_expr(e4, &init_env);
    bc_res_t bc = emit_bc(e4, 17, 0);
    free_expr(e4);
    return (compile_res_t){n0, n1, bc.cnt, bc.h, (ok && v0 == v1) ? 1 : 0};
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc >= 4 && strcmp(argv[1], "one") == 0) {
        compile_res_t r = compile_one(atoll(argv[2]), atoll(argv[3]));
        printf("orig=%" PRId64 " opt=%" PRId64 " bc=%" PRId64 " hash=%" PRId64 " ok=%" PRId64 "\n",
               r.orig, r.opt, r.bc, r.hash, r.ok);
        return r.ok ? 0 : 1;
    }
    int64_t iters = argc >= 2 ? atoll(argv[1]) : 500;
    int64_t depth = argc >= 3 ? atoll(argv[2]) : 9;

    uint64_t t0 = now_ns();
    int64_t acc_orig = 0, acc_opt = 0, acc_bc = 0, acc_hash = 17, ok = 1;
    for (int64_t i = 0; i < iters; ++i) {
        compile_res_t r = compile_one(depth, 1000 + i * 7919);
        if (!r.ok) { ok = 0; break; }
        acc_orig += r.orig;
        acc_opt += r.opt;
        acc_bc += r.bc;
        acc_hash = hash_step(acc_hash, r.hash);
    }
    uint64_t t1 = now_ns();
    double ms = (double)(t1 - t0) / 1e6;
    printf("orig=%" PRId64 " opt=%" PRId64 " bc=%" PRId64 " hash=%" PRId64 " ok=%" PRId64 " ms=%.3f allocs=%" PRIu64 " gcs=0\n",
           acc_orig, acc_opt, acc_bc, acc_hash, ok, ms, total_allocs);
    return ok ? 0 : 1;
}
