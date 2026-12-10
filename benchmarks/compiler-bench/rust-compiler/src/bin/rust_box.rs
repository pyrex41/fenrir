use std::time::Instant;

enum Expr {
    Lit(i64),
    Var(i64),
    Neg(Box<Expr>),
    Add(Box<Expr>, Box<Expr>),
    Sub(Box<Expr>, Box<Expr>),
    Mul(Box<Expr>, Box<Expr>),
    IfZ(Box<Expr>, Box<Expr>, Box<Expr>),
    Let(i64, Box<Expr>, Box<Expr>),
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

fn opt_fold(e: Expr, allocs: &mut u64) -> Expr {
    match e {
        Expr::Lit(n) => Expr::Lit(clamp_mod(n)),
        Expr::Var(id) => Expr::Var(id),
        Expr::Neg(a) => match opt_fold(*a, allocs) {
            Expr::Lit(n) => Expr::Lit(clamp_mod(-n)),
            Expr::Neg(x) => *x,
            other => {
                *allocs += 1;
                Expr::Neg(Box::new(other))
            }
        },
        Expr::Add(a, b) => {
            let a = opt_fold(*a, allocs);
            let b = opt_fold(*b, allocs);
            match (a, b) {
                (Expr::Lit(0), b) => b,
                (a, Expr::Lit(0)) => a,
                (Expr::Lit(x), Expr::Lit(y)) => Expr::Lit(clamp_mod(x + y)),
                (a, b) => {
                    *allocs += 2;
                    Expr::Add(Box::new(a), Box::new(b))
                }
            }
        }
        Expr::Sub(a, b) => {
            let a = opt_fold(*a, allocs);
            let b = opt_fold(*b, allocs);
            match (a, b) {
                (a, Expr::Lit(0)) => a,
                (Expr::Lit(x), Expr::Lit(y)) => Expr::Lit(clamp_mod(x - y)),
                (a, b) => {
                    *allocs += 2;
                    Expr::Sub(Box::new(a), Box::new(b))
                }
            }
        }
        Expr::Mul(a, b) => {
            let a = opt_fold(*a, allocs);
            let b = opt_fold(*b, allocs);
            match (a, b) {
                (Expr::Lit(0), _) | (_, Expr::Lit(0)) => Expr::Lit(0),
                (Expr::Lit(1), b) => b,
                (a, Expr::Lit(1)) => a,
                (Expr::Lit(x), Expr::Lit(y)) => Expr::Lit(clamp_mod(x * y)),
                (a, b) => {
                    *allocs += 2;
                    Expr::Mul(Box::new(a), Box::new(b))
                }
            }
        }
        Expr::IfZ(c, t, f) => match opt_fold(*c, allocs) {
            Expr::Lit(0) => opt_fold(*t, allocs),
            Expr::Lit(_) => opt_fold(*f, allocs),
            other => {
                let t2 = opt_fold(*t, allocs);
                let f2 = opt_fold(*f, allocs);
                *allocs += 3;
                Expr::IfZ(Box::new(other), Box::new(t2), Box::new(f2))
            }
        },
        Expr::Let(id, rhs, body) => {
            let r2 = opt_fold(*rhs, allocs);
            let b2 = opt_fold(*body, allocs);
            *allocs += 2;
            Expr::Let(id, Box::new(r2), Box::new(b2))
        }
    }
}

fn subst_lit(e: Expr, target: i64, val: i64, allocs: &mut u64) -> Expr {
    match e {
        Expr::Lit(n) => Expr::Lit(n),
        Expr::Var(id) => {
            if id == target {
                Expr::Lit(val)
            } else {
                Expr::Var(id)
            }
        }
        Expr::Neg(a) => {
            let a2 = subst_lit(*a, target, val, allocs);
            *allocs += 1;
            Expr::Neg(Box::new(a2))
        }
        Expr::Add(a, b) => {
            let a2 = subst_lit(*a, target, val, allocs);
            let b2 = subst_lit(*b, target, val, allocs);
            *allocs += 2;
            Expr::Add(Box::new(a2), Box::new(b2))
        }
        Expr::Sub(a, b) => {
            let a2 = subst_lit(*a, target, val, allocs);
            let b2 = subst_lit(*b, target, val, allocs);
            *allocs += 2;
            Expr::Sub(Box::new(a2), Box::new(b2))
        }
        Expr::Mul(a, b) => {
            let a2 = subst_lit(*a, target, val, allocs);
            let b2 = subst_lit(*b, target, val, allocs);
            *allocs += 2;
            Expr::Mul(Box::new(a2), Box::new(b2))
        }
        Expr::IfZ(c, t, f) => {
            let c2 = subst_lit(*c, target, val, allocs);
            let t2 = subst_lit(*t, target, val, allocs);
            let f2 = subst_lit(*f, target, val, allocs);
            *allocs += 3;
            Expr::IfZ(Box::new(c2), Box::new(t2), Box::new(f2))
        }
        Expr::Let(id, rhs, body) => {
            let r2 = subst_lit(*rhs, target, val, allocs);
            if id == target {
                *allocs += 1;
                Expr::Let(id, Box::new(r2), body)
            } else {
                let b2 = subst_lit(*body, target, val, allocs);
                *allocs += 2;
                Expr::Let(id, Box::new(r2), Box::new(b2))
            }
        }
    }
}

fn opt_inline(e: Expr, allocs: &mut u64) -> Expr {
    match e {
        Expr::Lit(n) => Expr::Lit(n),
        Expr::Var(id) => Expr::Var(id),
        Expr::Neg(a) => {
            let a2 = opt_inline(*a, allocs);
            *allocs += 1;
            Expr::Neg(Box::new(a2))
        }
        Expr::Add(a, b) => {
            let a2 = opt_inline(*a, allocs);
            let b2 = opt_inline(*b, allocs);
            *allocs += 2;
            Expr::Add(Box::new(a2), Box::new(b2))
        }
        Expr::Sub(a, b) => {
            let a2 = opt_inline(*a, allocs);
            let b2 = opt_inline(*b, allocs);
            *allocs += 2;
            Expr::Sub(Box::new(a2), Box::new(b2))
        }
        Expr::Mul(a, b) => {
            let a2 = opt_inline(*a, allocs);
            let b2 = opt_inline(*b, allocs);
            *allocs += 2;
            Expr::Mul(Box::new(a2), Box::new(b2))
        }
        Expr::IfZ(c, t, f) => {
            let c2 = opt_inline(*c, allocs);
            let t2 = opt_inline(*t, allocs);
            let f2 = opt_inline(*f, allocs);
            *allocs += 3;
            Expr::IfZ(Box::new(c2), Box::new(t2), Box::new(f2))
        }
        Expr::Let(id, rhs, body) => match opt_inline(*rhs, allocs) {
            Expr::Lit(v) => {
                let sub = subst_lit(*body, id, v, allocs);
                opt_inline(sub, allocs)
            }
            other => {
                let b2 = opt_inline(*body, allocs);
                *allocs += 2;
                Expr::Let(id, Box::new(other), Box::new(b2))
            }
        },
    }
}

fn opt_dce(e: Expr, allocs: &mut u64) -> Expr {
    match e {
        Expr::Lit(n) => Expr::Lit(n),
        Expr::Var(id) => Expr::Var(id),
        Expr::Neg(a) => {
            let a2 = opt_dce(*a, allocs);
            *allocs += 1;
            Expr::Neg(Box::new(a2))
        }
        Expr::Add(a, b) => {
            let a2 = opt_dce(*a, allocs);
            let b2 = opt_dce(*b, allocs);
            *allocs += 2;
            Expr::Add(Box::new(a2), Box::new(b2))
        }
        Expr::Sub(a, b) => {
            let a2 = opt_dce(*a, allocs);
            let b2 = opt_dce(*b, allocs);
            *allocs += 2;
            Expr::Sub(Box::new(a2), Box::new(b2))
        }
        Expr::Mul(a, b) => {
            let a2 = opt_dce(*a, allocs);
            let b2 = opt_dce(*b, allocs);
            *allocs += 2;
            Expr::Mul(Box::new(a2), Box::new(b2))
        }
        Expr::IfZ(c, t, f) => {
            let c2 = opt_dce(*c, allocs);
            let t2 = opt_dce(*t, allocs);
            let f2 = opt_dce(*f, allocs);
            *allocs += 3;
            Expr::IfZ(Box::new(c2), Box::new(t2), Box::new(f2))
        }
        Expr::Let(id, rhs, body) => {
            let b2 = opt_dce(*body, allocs);
            if uses_var(&b2, id) {
                let r2 = opt_dce(*rhs, allocs);
                *allocs += 2;
                Expr::Let(id, Box::new(r2), Box::new(b2))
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

fn gen_expr(depth: i64, nvars: i64, seed: &mut i64, allocs: &mut u64) -> Expr {
    let s1 = next_rng(*seed);
    *seed = s1;
    if depth <= 0 {
        if nvars > 0 && mod_pos(s1, 3) == 0 {
            return Expr::Var(mod_pos(s1, nvars));
        }
        return Expr::Lit(mod_pos(s1, 21) - 10);
    }
    match mod_pos(s1, 10) {
        0 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 1;
            Expr::Neg(Box::new(a))
        }
        1 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            let b = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Add(Box::new(a), Box::new(b))
        }
        2 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            let b = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Sub(Box::new(a), Box::new(b))
        }
        3 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            let b = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Mul(Box::new(a), Box::new(b))
        }
        4 => {
            let c = gen_expr(depth - 1, nvars, seed, allocs);
            let t = gen_expr(depth - 1, nvars, seed, allocs);
            let f = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 3;
            Expr::IfZ(Box::new(c), Box::new(t), Box::new(f))
        }
        5 => {
            let r = gen_expr(depth - 1, nvars, seed, allocs);
            let b = gen_expr(depth - 1, nvars + 1, seed, allocs);
            *allocs += 2;
            Expr::Let(nvars, Box::new(r), Box::new(b))
        }
        6 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Add(Box::new(a), Box::new(Expr::Lit(0)))
        }
        7 => {
            let v = mod_pos(s1, 11) - 5;
            let b = gen_expr(depth - 1, nvars + 1, seed, allocs);
            *allocs += 2;
            Expr::Let(nvars, Box::new(Expr::Lit(v)), Box::new(b))
        }
        8 => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Neg(Box::new(Expr::Neg(Box::new(a))))
        }
        _ => {
            let a = gen_expr(depth - 1, nvars, seed, allocs);
            let b = gen_expr(depth - 1, nvars, seed, allocs);
            *allocs += 2;
            Expr::Mul(Box::new(a), Box::new(b))
        }
    }
}

fn compile_one(depth: i64, seed: i64, allocs: &mut u64) -> (i64, i64, i64, i64, i64) {
    let mut s = seed;
    let e0 = gen_expr(depth, 1, &mut s, allocs);
    let init_env = Env::Bind(0, 7, &Env::Nil);
    let ok = check_expr(&e0, &init_env);
    let n0 = count_nodes(&e0);
    let v0 = eval_expr(&e0, &init_env);
    let e1 = opt_fold(e0, allocs);
    let e2 = opt_inline(e1, allocs);
    let e3 = opt_fold(e2, allocs);
    let e4 = opt_dce(e3, allocs);
    let n1 = count_nodes(&e4);
    let v1 = eval_expr(&e4, &init_env);
    let (h, bc) = emit_bc(&e4, 17, 0);
    (n0, n1, bc, h, if ok && v0 == v1 { 1 } else { 0 })
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let mut allocs: u64 = 0;
    if args.len() >= 4 && args[1] == "one" {
        let depth: i64 = args[2].parse().unwrap();
        let seed: i64 = args[3].parse().unwrap();
        let (orig, opt, bc, hash, ok) = compile_one(depth, seed, &mut allocs);
        println!("orig={orig} opt={opt} bc={bc} hash={hash} ok={ok}");
        std::process::exit(if ok == 1 { 0 } else { 1 });
    }
    let iters: i64 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(500);
    let depth: i64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(9);

    let t0 = Instant::now();
    let (mut acc_orig, mut acc_opt, mut acc_bc, mut acc_hash, mut ok) = (0, 0, 0, 17, 1);
    for i in 0..iters {
        let (orig, opt, bc, hash, ok1) = compile_one(depth, 1000 + i * 7919, &mut allocs);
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
