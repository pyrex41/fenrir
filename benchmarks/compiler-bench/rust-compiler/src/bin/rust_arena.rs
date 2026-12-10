use bumpalo::Bump;
use std::time::Instant;

#[derive(Clone, Copy)]
enum Expr<'a> {
    Lit(i64),
    Var(i64),
    Neg(&'a Expr<'a>),
    Add(&'a Expr<'a>, &'a Expr<'a>),
    Sub(&'a Expr<'a>, &'a Expr<'a>),
    Mul(&'a Expr<'a>, &'a Expr<'a>),
    IfZ(&'a Expr<'a>, &'a Expr<'a>, &'a Expr<'a>),
    Let(i64, &'a Expr<'a>, &'a Expr<'a>),
}

enum Env<'a> {
    Nil,
    Bind(i64, i64, &'a Env<'a>),
}

fn env_has(mut env: &Env, id: i64) -> bool {
    loop {
        match env {
            Env::Nil => return false,
            Env::Bind(k, _, rest) => {
                if *k == id {
                    return true;
                }
                env = rest;
            }
        }
    }
}

fn env_get(mut env: &Env, id: i64) -> i64 {
    loop {
        match env {
            Env::Nil => return 0,
            Env::Bind(k, v, rest) => {
                if *k == id {
                    return *v;
                }
                env = rest;
            }
        }
    }
}

fn clamp_mod(x: i64) -> i64 {
    x % 1_000_003
}

fn alloc<'a>(arena: &'a Bump, e: Expr<'a>, allocs: &mut u64) -> &'a Expr<'a> {
    *allocs += 1;
    arena.alloc(e)
}

fn check_expr(e: &Expr, env: &Env) -> bool {
    match e {
        Expr::Lit(_) => true,
        Expr::Var(id) => env_has(env, *id),
        Expr::Neg(a) => check_expr(a, env),
        Expr::Add(a, b) | Expr::Sub(a, b) | Expr::Mul(a, b) => {
            check_expr(a, env) && check_expr(b, env)
        }
        Expr::IfZ(c, t, f) => check_expr(c, env) && check_expr(t, env) && check_expr(f, env),
        Expr::Let(id, rhs, body) => {
            check_expr(rhs, env) && check_expr(body, &Env::Bind(*id, 0, env))
        }
    }
}

fn count_nodes(e: &Expr) -> i64 {
    match e {
        Expr::Lit(_) | Expr::Var(_) => 1,
        Expr::Neg(a) => 1 + count_nodes(a),
        Expr::Add(a, b) | Expr::Sub(a, b) | Expr::Mul(a, b) | Expr::Let(_, a, b) => {
            1 + count_nodes(a) + count_nodes(b)
        }
        Expr::IfZ(c, t, f) => 1 + count_nodes(c) + count_nodes(t) + count_nodes(f),
    }
}

fn uses_var(e: &Expr, target: i64) -> bool {
    match e {
        Expr::Lit(_) => false,
        Expr::Var(id) => *id == target,
        Expr::Neg(a) => uses_var(a, target),
        Expr::Add(a, b) | Expr::Sub(a, b) | Expr::Mul(a, b) => {
            uses_var(a, target) || uses_var(b, target)
        }
        Expr::IfZ(c, t, f) => uses_var(c, target) || uses_var(t, target) || uses_var(f, target),
        Expr::Let(id, rhs, body) => {
            uses_var(rhs, target) || (*id != target && uses_var(body, target))
        }
    }
}

fn eval_expr(e: &Expr, env: &Env) -> i64 {
    match e {
        Expr::Lit(n) => clamp_mod(*n),
        Expr::Var(id) => env_get(env, *id),
        Expr::Neg(a) => clamp_mod(-eval_expr(a, env)),
        Expr::Add(a, b) => clamp_mod(eval_expr(a, env) + eval_expr(b, env)),
        Expr::Sub(a, b) => clamp_mod(eval_expr(a, env) - eval_expr(b, env)),
        Expr::Mul(a, b) => clamp_mod(eval_expr(a, env) * eval_expr(b, env)),
        Expr::IfZ(c, t, f) => {
            if eval_expr(c, env) == 0 {
                eval_expr(t, env)
            } else {
                eval_expr(f, env)
            }
        }
        Expr::Let(id, rhs, body) => {
            let v = eval_expr(rhs, env);
            eval_expr(body, &Env::Bind(*id, v, env))
        }
    }
}

fn opt_fold<'a>(arena: &'a Bump, e: &'a Expr<'a>, allocs: &mut u64) -> &'a Expr<'a> {
    match *e {
        Expr::Lit(n) => alloc(arena, Expr::Lit(clamp_mod(n)), allocs),
        Expr::Var(_) => e,
        Expr::Neg(a) => {
            let a2 = opt_fold(arena, a, allocs);
            match *a2 {
                Expr::Lit(n) => alloc(arena, Expr::Lit(clamp_mod(-n)), allocs),
                Expr::Neg(x) => x,
                _ => alloc(arena, Expr::Neg(a2), allocs),
            }
        }
        Expr::Add(a, b) => {
            let a2 = opt_fold(arena, a, allocs);
            let b2 = opt_fold(arena, b, allocs);
            match (*a2, *b2) {
                (Expr::Lit(0), _) => b2,
                (_, Expr::Lit(0)) => a2,
                (Expr::Lit(x), Expr::Lit(y)) => alloc(arena, Expr::Lit(clamp_mod(x + y)), allocs),
                _ => alloc(arena, Expr::Add(a2, b2), allocs),
            }
        }
        Expr::Sub(a, b) => {
            let a2 = opt_fold(arena, a, allocs);
            let b2 = opt_fold(arena, b, allocs);
            match (*a2, *b2) {
                (_, Expr::Lit(0)) => a2,
                (Expr::Lit(x), Expr::Lit(y)) => alloc(arena, Expr::Lit(clamp_mod(x - y)), allocs),
                _ => alloc(arena, Expr::Sub(a2, b2), allocs),
            }
        }
        Expr::Mul(a, b) => {
            let a2 = opt_fold(arena, a, allocs);
            let b2 = opt_fold(arena, b, allocs);
            match (*a2, *b2) {
                (Expr::Lit(0), _) | (_, Expr::Lit(0)) => alloc(arena, Expr::Lit(0), allocs),
                (Expr::Lit(1), _) => b2,
                (_, Expr::Lit(1)) => a2,
                (Expr::Lit(x), Expr::Lit(y)) => alloc(arena, Expr::Lit(clamp_mod(x * y)), allocs),
                _ => alloc(arena, Expr::Mul(a2, b2), allocs),
            }
        }
        Expr::IfZ(c, t, f) => {
            let c2 = opt_fold(arena, c, allocs);
            match *c2 {
                Expr::Lit(0) => opt_fold(arena, t, allocs),
                Expr::Lit(_) => opt_fold(arena, f, allocs),
                _ => {
                    let t2 = opt_fold(arena, t, allocs);
                    let f2 = opt_fold(arena, f, allocs);
                    alloc(arena, Expr::IfZ(c2, t2, f2), allocs)
                }
            }
        }
        Expr::Let(id, rhs, body) => {
            let r2 = opt_fold(arena, rhs, allocs);
            let b2 = opt_fold(arena, body, allocs);
            alloc(arena, Expr::Let(id, r2, b2), allocs)
        }
    }
}

fn subst_lit<'a>(
    arena: &'a Bump,
    e: &'a Expr<'a>,
    target: i64,
    val: i64,
    allocs: &mut u64,
) -> &'a Expr<'a> {
    match *e {
        Expr::Lit(_) => e,
        Expr::Var(id) => {
            if id == target {
                alloc(arena, Expr::Lit(val), allocs)
            } else {
                e
            }
        }
        Expr::Neg(a) => {
            let a2 = subst_lit(arena, a, target, val, allocs);
            alloc(arena, Expr::Neg(a2), allocs)
        }
        Expr::Add(a, b) => {
            let a2 = subst_lit(arena, a, target, val, allocs);
            let b2 = subst_lit(arena, b, target, val, allocs);
            alloc(arena, Expr::Add(a2, b2), allocs)
        }
        Expr::Sub(a, b) => {
            let a2 = subst_lit(arena, a, target, val, allocs);
            let b2 = subst_lit(arena, b, target, val, allocs);
            alloc(arena, Expr::Sub(a2, b2), allocs)
        }
        Expr::Mul(a, b) => {
            let a2 = subst_lit(arena, a, target, val, allocs);
            let b2 = subst_lit(arena, b, target, val, allocs);
            alloc(arena, Expr::Mul(a2, b2), allocs)
        }
        Expr::IfZ(c, t, f) => {
            let c2 = subst_lit(arena, c, target, val, allocs);
            let t2 = subst_lit(arena, t, target, val, allocs);
            let f2 = subst_lit(arena, f, target, val, allocs);
            alloc(arena, Expr::IfZ(c2, t2, f2), allocs)
        }
        Expr::Let(id, rhs, body) => {
            let r2 = subst_lit(arena, rhs, target, val, allocs);
            if id == target {
                alloc(arena, Expr::Let(id, r2, body), allocs)
            } else {
                let b2 = subst_lit(arena, body, target, val, allocs);
                alloc(arena, Expr::Let(id, r2, b2), allocs)
            }
        }
    }
}

fn opt_inline<'a>(arena: &'a Bump, e: &'a Expr<'a>, allocs: &mut u64) -> &'a Expr<'a> {
    match *e {
        Expr::Lit(_) | Expr::Var(_) => e,
        Expr::Neg(a) => {
            let a2 = opt_inline(arena, a, allocs);
            alloc(arena, Expr::Neg(a2), allocs)
        }
        Expr::Add(a, b) => {
            let a2 = opt_inline(arena, a, allocs);
            let b2 = opt_inline(arena, b, allocs);
            alloc(arena, Expr::Add(a2, b2), allocs)
        }
        Expr::Sub(a, b) => {
            let a2 = opt_inline(arena, a, allocs);
            let b2 = opt_inline(arena, b, allocs);
            alloc(arena, Expr::Sub(a2, b2), allocs)
        }
        Expr::Mul(a, b) => {
            let a2 = opt_inline(arena, a, allocs);
            let b2 = opt_inline(arena, b, allocs);
            alloc(arena, Expr::Mul(a2, b2), allocs)
        }
        Expr::IfZ(c, t, f) => {
            let c2 = opt_inline(arena, c, allocs);
            let t2 = opt_inline(arena, t, allocs);
            let f2 = opt_inline(arena, f, allocs);
            alloc(arena, Expr::IfZ(c2, t2, f2), allocs)
        }
        Expr::Let(id, rhs, body) => {
            let r2 = opt_inline(arena, rhs, allocs);
            if let Expr::Lit(v) = *r2 {
                let sub = subst_lit(arena, body, id, v, allocs);
                opt_inline(arena, sub, allocs)
            } else {
                let b2 = opt_inline(arena, body, allocs);
                alloc(arena, Expr::Let(id, r2, b2), allocs)
            }
        }
    }
}

fn opt_dce<'a>(arena: &'a Bump, e: &'a Expr<'a>, allocs: &mut u64) -> &'a Expr<'a> {
    match *e {
        Expr::Lit(_) | Expr::Var(_) => e,
        Expr::Neg(a) => {
            let a2 = opt_dce(arena, a, allocs);
            alloc(arena, Expr::Neg(a2), allocs)
        }
        Expr::Add(a, b) => {
            let a2 = opt_dce(arena, a, allocs);
            let b2 = opt_dce(arena, b, allocs);
            alloc(arena, Expr::Add(a2, b2), allocs)
        }
        Expr::Sub(a, b) => {
            let a2 = opt_dce(arena, a, allocs);
            let b2 = opt_dce(arena, b, allocs);
            alloc(arena, Expr::Sub(a2, b2), allocs)
        }
        Expr::Mul(a, b) => {
            let a2 = opt_dce(arena, a, allocs);
            let b2 = opt_dce(arena, b, allocs);
            alloc(arena, Expr::Mul(a2, b2), allocs)
        }
        Expr::IfZ(c, t, f) => {
            let c2 = opt_dce(arena, c, allocs);
            let t2 = opt_dce(arena, t, allocs);
            let f2 = opt_dce(arena, f, allocs);
            alloc(arena, Expr::IfZ(c2, t2, f2), allocs)
        }
        Expr::Let(id, rhs, body) => {
            let b2 = opt_dce(arena, body, allocs);
            if uses_var(b2, id) {
                let r2 = opt_dce(arena, rhs, allocs);
                alloc(arena, Expr::Let(id, r2, b2), allocs)
            } else {
                b2
            }
        }
    }
}

fn hash_step(h: i64, op: i64) -> i64 {
    let v = h * 131 + (op + 1_000_007);
    let r = v % 1_000_000_007;
    if r < 0 { r + 1_000_000_007 } else { r }
}

fn emit_bc(e: &Expr, h: i64, cnt: i64) -> (i64, i64) {
    match e {
        Expr::Lit(n) => (hash_step(hash_step(h, 1), *n), cnt + 1),
        Expr::Var(id) => (hash_step(hash_step(h, 2), *id), cnt + 1),
        Expr::Neg(a) => {
            let (h1, c1) = emit_bc(a, h, cnt);
            (hash_step(h1, 3), c1 + 1)
        }
        Expr::Add(a, b) => {
            let (h1, c1) = emit_bc(a, h, cnt);
            let (h2, c2) = emit_bc(b, h1, c1);
            (hash_step(h2, 4), c2 + 1)
        }
        Expr::Sub(a, b) => {
            let (h1, c1) = emit_bc(a, h, cnt);
            let (h2, c2) = emit_bc(b, h1, c1);
            (hash_step(h2, 5), c2 + 1)
        }
        Expr::Mul(a, b) => {
            let (h1, c1) = emit_bc(a, h, cnt);
            let (h2, c2) = emit_bc(b, h1, c1);
            (hash_step(h2, 6), c2 + 1)
        }
        Expr::IfZ(c, t, f) => {
            let (h1, c1) = emit_bc(c, h, cnt);
            let (h2, c2) = emit_bc(t, hash_step(h1, 7), c1 + 1);
            let (h3, c3) = emit_bc(f, hash_step(h2, 8), c2 + 1);
            (hash_step(h3, 9), c3 + 1)
        }
        Expr::Let(id, rhs, body) => {
            let (h1, c1) = emit_bc(rhs, h, cnt);
            let (h2, c2) = emit_bc(body, hash_step(hash_step(h1, 10), *id), c1 + 1);
            (hash_step(h2, 11), c2 + 1)
        }
    }
}

fn next_rng(s: i64) -> i64 {
    let v = s * 1_103_515_245 + 12_345;
    let r = v % 2_147_483_647;
    if r < 0 { r + 2_147_483_647 } else { r }
}

fn mod_pos(x: i64, m: i64) -> i64 {
    let r = x % m;
    if r < 0 { r + m } else { r }
}

fn gen_expr<'a>(
    arena: &'a Bump,
    depth: i64,
    nvars: i64,
    seed: &mut i64,
    allocs: &mut u64,
) -> &'a Expr<'a> {
    let s1 = next_rng(*seed);
    *seed = s1;
    if depth <= 0 {
        if nvars > 0 && mod_pos(s1, 3) == 0 {
            return alloc(arena, Expr::Var(mod_pos(s1, nvars)), allocs);
        }
        return alloc(arena, Expr::Lit(mod_pos(s1, 21) - 10), allocs);
    }
    match mod_pos(s1, 10) {
        0 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::Neg(a), allocs)
        }
        1 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let b = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::Add(a, b), allocs)
        }
        2 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let b = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::Sub(a, b), allocs)
        }
        3 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let b = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::Mul(a, b), allocs)
        }
        4 => {
            let c = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let t = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let f = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::IfZ(c, t, f), allocs)
        }
        5 => {
            let r = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let b = gen_expr(arena, depth - 1, nvars + 1, seed, allocs);
            alloc(arena, Expr::Let(nvars, r, b), allocs)
        }
        6 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let z = alloc(arena, Expr::Lit(0), allocs);
            alloc(arena, Expr::Add(a, z), allocs)
        }
        7 => {
            let v = mod_pos(s1, 11) - 5;
            let lit = alloc(arena, Expr::Lit(v), allocs);
            let b = gen_expr(arena, depth - 1, nvars + 1, seed, allocs);
            alloc(arena, Expr::Let(nvars, lit, b), allocs)
        }
        8 => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let n1 = alloc(arena, Expr::Neg(a), allocs);
            alloc(arena, Expr::Neg(n1), allocs)
        }
        _ => {
            let a = gen_expr(arena, depth - 1, nvars, seed, allocs);
            let b = gen_expr(arena, depth - 1, nvars, seed, allocs);
            alloc(arena, Expr::Mul(a, b), allocs)
        }
    }
}

fn compile_one(arena: &mut Bump, depth: i64, seed: i64, allocs: &mut u64) -> (i64, i64, i64, i64, i64) {
    arena.reset();
    let mut s = seed;
    let e0 = gen_expr(arena, depth, 1, &mut s, allocs);
    let init_env = Env::Bind(0, 7, &Env::Nil);
    let ok = check_expr(e0, &init_env);
    let n0 = count_nodes(e0);
    let v0 = eval_expr(e0, &init_env);
    let e1 = opt_fold(arena, e0, allocs);
    let e2 = opt_inline(arena, e1, allocs);
    let e3 = opt_fold(arena, e2, allocs);
    let e4 = opt_dce(arena, e3, allocs);
    let n1 = count_nodes(e4);
    let v1 = eval_expr(e4, &init_env);
    let (h, bc) = emit_bc(e4, 17, 0);
    (n0, n1, bc, h, if ok && v0 == v1 { 1 } else { 0 })
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let mut allocs: u64 = 0;
    let mut arena = Bump::with_capacity(1 << 20);
    if args.len() >= 4 && args[1] == "one" {
        let depth: i64 = args[2].parse().unwrap();
        let seed: i64 = args[3].parse().unwrap();
        let (orig, opt, bc, hash, ok) = compile_one(&mut arena, depth, seed, &mut allocs);
        println!("orig={orig} opt={opt} bc={bc} hash={hash} ok={ok}");
        std::process::exit(if ok == 1 { 0 } else { 1 });
    }
    let iters: i64 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(500);
    let depth: i64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(9);

    let t0 = Instant::now();
    let (mut acc_orig, mut acc_opt, mut acc_bc, mut acc_hash, mut ok) = (0, 0, 0, 17, 1);
    for i in 0..iters {
        let (orig, opt, bc, hash, ok1) =
            compile_one(&mut arena, depth, 1000 + i * 7919, &mut allocs);
        if ok1 == 0 {
            ok = 0;
            break;
        }
        acc_orig += orig;
        acc_opt += opt;
        acc_bc += bc;
        acc_hash = hash_step(acc_hash, hash);
    }
    let ms = t0.elapsed().as_secs_f64() * 1000.0;
    println!(
        "orig={acc_orig} opt={acc_opt} bc={acc_bc} hash={acc_hash} ok={ok} ms={ms:.3} allocs={allocs} gcs=0"
    );
    std::process::exit(if ok == 1 { 0 } else { 1 });
}
