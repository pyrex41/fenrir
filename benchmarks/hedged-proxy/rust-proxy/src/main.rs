use std::time::{Duration, Instant};
use tokio::sync::mpsc;
use tokio::task::JoinSet;

enum Reply {
    Ok(i64, i64),
    Err,
    Timeout,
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

fn hash_step(h: i64, x: i64) -> i64 {
    let v = h * 131 + (x + 1_000_007);
    let r = v % 1_000_000_007;
    if r < 0 { r + 1_000_000_007 } else { r }
}

fn replica_lat(s: i64) -> i64 {
    if mod_pos(s, 100) < 15 {
        5000 + mod_pos(next_rng(s), 20000)
    } else {
        100 + mod_pos(next_rng(s), 400)
    }
}

fn replica_err(s: i64) -> bool {
    mod_pos(next_rng(next_rng(s)), 100) < 10
}

// NOTE: virtual time is scaled 1000x (replica microseconds -> tokio milliseconds) because
// Tokio's timer wheel has 1 ms resolution, which would otherwise collapse sub-ms ordering.
async fn hedge_one(req_id: i64, seed: i64) -> (i64, i64, i64) {
    let s0 = next_rng(seed);
    let s1 = next_rng(s0);
    let s2 = next_rng(s1);
    let specs = [
        (0i64, replica_lat(s0), replica_err(s0)),
        (1i64, replica_lat(s1), replica_err(s1)),
        (2i64, replica_lat(s2), replica_err(s2)),
    ];

    let (tx, mut rx) = mpsc::channel::<Reply>(4);
    let mut set = JoinSet::new();

    for (rid, lat, is_err) in specs {
        let tx = tx.clone();
        set.spawn(async move {
            tokio::time::sleep(Duration::from_millis(lat as u64)).await;
            let msg = if is_err {
                Reply::Err
            } else {
                Reply::Ok(req_id * 10 + rid, lat)
            };
            let _ = tx.send(msg).await;
        });
    }
    {
        let tx = tx.clone();
        set.spawn(async move {
            tokio::time::sleep(Duration::from_millis(3000)).await;
            let _ = tx.send(Reply::Timeout).await;
        });
    }
    drop(tx);

    let mut errs = 0;
    let res = loop {
        if errs >= 3 {
            break (2, 0, 0);
        }
        match rx.recv().await {
            Some(Reply::Ok(val, lat)) => break (0, val, lat),
            Some(Reply::Err) => errs += 1,
            Some(Reply::Timeout) | None => break (1, 0, 3000),
        }
    };

    // Structured cancellation: abort and join all losing tasks before returning
    set.abort_all();
    rx.close();
    while set.join_next().await.is_some() {}
    res
}

#[tokio::main(flavor = "current_thread")]
async fn main() {
    let args: Vec<String> = std::env::args().collect();
    let n: i64 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(1000);
    let live = args.get(2).map(|s| s == "live").unwrap_or(false);
    if !live {
        tokio::time::pause();
    }

    let t0 = Instant::now();
    let (mut ok_cnt, mut to_cnt, mut err_cnt, mut sum_lat, mut acc_hash) = (0i64, 0i64, 0i64, 0i64, 17i64);
    for i in 0..n {
        let (st, val, lat) = hedge_one(i, 1000 + i * 7919).await;
        match st {
            0 => ok_cnt += 1,
            1 => to_cnt += 1,
            _ => err_cnt += 1,
        }
        sum_lat += lat;
        acc_hash = hash_step(hash_step(acc_hash, st), val);
    }
    let ms = t0.elapsed().as_secs_f64() * 1000.0;
    println!("(tuple {ok_cnt} {to_cnt} {err_cnt} {sum_lat} {acc_hash})");
    eprintln!("ms={ms:.3}");
}
