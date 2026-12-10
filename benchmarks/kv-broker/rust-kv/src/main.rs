use im_rc::OrdMap;
use std::cell::RefCell;
use std::collections::HashMap;
use std::rc::Rc;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::TcpListener;
use tokio::sync::mpsc;
use tokio::task::LocalSet;

const MAX_SNAPS: usize = 4;
const MAX_TOPICS: i64 = 16;

struct Peer {
    subs: u16,
    tx: mpsc::UnboundedSender<String>,
}

struct BrokerState {
    live: OrdMap<i64, i64>,
    snaps: [Option<OrdMap<i64, i64>>; MAX_SNAPS],
    ops: i64,
    active_snaps: i64,
    next_id: u64,
    peers: HashMap<u64, Peer>,
}

impl BrokerState {
    fn new() -> Self {
        Self {
            live: OrdMap::new(),
            snaps: [None, None, None, None],
            ops: 0,
            active_snaps: 0,
            next_id: 1,
            peers: HashMap::new(),
        }
    }
}

fn parse_i64_tok(s: &str, pos: &mut usize) -> Option<i64> {
    let bytes = s.as_bytes();
    let mut i = *pos;
    while i < bytes.len() && bytes[i] == b' ' {
        i += 1;
    }
    if i >= bytes.len() {
        return None;
    }
    let start = i;
    if bytes[i] == b'-' {
        i += 1;
    }
    if i >= bytes.len() || !bytes[i].is_ascii_digit() {
        return None;
    }
    while i < bytes.len() && bytes[i].is_ascii_digit() {
        i += 1;
    }
    let val = s[start..i].parse::<i64>().ok()?;
    *pos = i;
    Some(val)
}

fn handle_line(state: &mut BrokerState, conn_id: u64, line: &str) -> (String, bool) {
    if line.is_empty() {
        return (String::new(), false);
    }
    if line.starts_with("GET ") {
        let mut pos = 4;
        let Some(k) = parse_i64_tok(line, &mut pos) else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        state.ops += 1;
        if !(0..256).contains(&k) {
            return ("$-1\r\n".into(), false);
        }
        return match state.live.get(&k) {
            Some(v) => (format!("${v}\r\n"), false),
            None => ("$-1\r\n".into(), false),
        };
    }
    if line.starts_with("SET ") {
        let mut pos = 4;
        let (Some(k), Some(v)) = (parse_i64_tok(line, &mut pos), parse_i64_tok(line, &mut pos))
        else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..256).contains(&k) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        state.live.insert(k, v);
        state.ops += 1;
        return ("+OK\r\n".into(), false);
    }
    if line.starts_with("DEL ") {
        let mut pos = 4;
        let Some(k) = parse_i64_tok(line, &mut pos) else {
            return (":0\r\n".into(), false);
        };
        if !(0..256).contains(&k) {
            return (":0\r\n".into(), false);
        }
        state.ops += 1;
        return match state.live.remove(&k) {
            Some(_) => (":1\r\n".into(), false),
            None => (":0\r\n".into(), false),
        };
    }
    if line.starts_with("SNAPSHOT ") {
        let mut pos = 9;
        let Some(sid) = parse_i64_tok(line, &mut pos) else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_SNAPS as i64).contains(&sid) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        let idx = sid as usize;
        if state.snaps[idx].is_none() {
            state.active_snaps += 1;
        }
        state.snaps[idx] = Some(state.live.clone());
        state.ops += 1;
        return ("+OK\r\n".into(), false);
    }
    if line.starts_with("SNAP_GET ") {
        let mut pos = 9;
        let (Some(sid), Some(k)) = (parse_i64_tok(line, &mut pos), parse_i64_tok(line, &mut pos))
        else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_SNAPS as i64).contains(&sid) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        state.ops += 1;
        let Some(snap) = &state.snaps[sid as usize] else {
            return ("-ERR no_snapshot\r\n".into(), false);
        };
        if !(0..256).contains(&k) {
            return ("$-1\r\n".into(), false);
        }
        return match snap.get(&k) {
            Some(v) => (format!("${v}\r\n"), false),
            None => ("$-1\r\n".into(), false),
        };
    }
    if line.starts_with("SNAP_CLOSE ") {
        let mut pos = 11;
        let Some(sid) = parse_i64_tok(line, &mut pos) else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_SNAPS as i64).contains(&sid) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        let idx = sid as usize;
        if state.snaps[idx].take().is_some() {
            state.active_snaps -= 1;
        }
        state.ops += 1;
        return ("+OK\r\n".into(), false);
    }
    if line.starts_with("SUBSCRIBE ") {
        let mut pos = 10;
        let Some(topic) = parse_i64_tok(line, &mut pos) else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_TOPICS).contains(&topic) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        if let Some(peer) = state.peers.get_mut(&conn_id) {
            peer.subs |= 1u16 << topic;
        }
        return ("+OK\r\n".into(), false);
    }
    if line.starts_with("UNSUBSCRIBE ") {
        let mut pos = 12;
        let Some(topic) = parse_i64_tok(line, &mut pos) else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_TOPICS).contains(&topic) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        if let Some(peer) = state.peers.get_mut(&conn_id) {
            peer.subs &= !(1u16 << topic);
        }
        return ("+OK\r\n".into(), false);
    }
    if line.starts_with("PUBLISH ") {
        let mut pos = 8;
        let (Some(topic), Some(val)) =
            (parse_i64_tok(line, &mut pos), parse_i64_tok(line, &mut pos))
        else {
            return ("-ERR bad_cmd\r\n".into(), false);
        };
        if !(0..MAX_TOPICS).contains(&topic) {
            return ("-ERR bad_cmd\r\n".into(), false);
        }
        let mask = 1u16 << topic;
        let msg = format!("MSG {topic} {val}\r\n");
        let mut delivered: i64 = 0;
        for peer in state.peers.values() {
            if (peer.subs & mask) != 0 && peer.tx.send(msg.clone()).is_ok() {
                delivered += 1;
            }
        }
        return (format!(":{delivered}\r\n"), false);
    }
    if line.starts_with("PING") {
        return ("+PONG\r\n".into(), false);
    }
    if line.starts_with("STATS") {
        return (
            format!("*{} {} {}\r\n", state.live.len(), state.ops, state.active_snaps),
            false,
        );
    }
    if line.starts_with("QUIT") {
        return ("+BYE\r\n".into(), true);
    }
    ("-ERR bad_cmd\r\n".into(), false)
}

#[tokio::main(flavor = "current_thread")]
async fn main() {
    let port: u16 = std::env::args()
        .nth(1)
        .and_then(|s| s.parse().ok())
        .unwrap_or(0);
    let listener = TcpListener::bind(("127.0.0.1", port))
        .await
        .expect("bind");
    let local = listener.local_addr().expect("local_addr");
    eprintln!("listening 127.0.0.1:{}", local.port());

    let state = Rc::new(RefCell::new(BrokerState::new()));
    let local_set = LocalSet::new();
    local_set
        .run_until(async move {
            loop {
                let Ok((stream, _)) = listener.accept().await else {
                    continue;
                };
                let _ = stream.set_nodelay(true);
                let state = state.clone();
                tokio::task::spawn_local(async move {
                    let (rd, mut wr) = stream.into_split();
                    let (tx, mut rx) = mpsc::unbounded_channel::<String>();
                    let conn_id = {
                        let mut st = state.borrow_mut();
                        let id = st.next_id;
                        st.next_id += 1;
                        st.peers.insert(id, Peer { subs: 0, tx: tx.clone() });
                        id
                    };

                    let writer = tokio::task::spawn_local(async move {
                        while let Some(msg) = rx.recv().await {
                            if wr.write_all(msg.as_bytes()).await.is_err() {
                                break;
                            }
                        }
                        let _ = wr.shutdown().await;
                    });

                    let mut reader = BufReader::new(rd);
                    let mut buf = String::new();
                    loop {
                        buf.clear();
                        match reader.read_line(&mut buf).await {
                            Ok(0) | Err(_) => break,
                            Ok(_) => {
                                let clean = buf.trim_end_matches(&['\r', '\n'][..]);
                                let (resp, close) =
                                    handle_line(&mut state.borrow_mut(), conn_id, clean);
                                if !resp.is_empty() && tx.send(resp).is_err() {
                                    break;
                                }
                                if close {
                                    break;
                                }
                            }
                        }
                    }

                    state.borrow_mut().peers.remove(&conn_id);
                    drop(tx);
                    let _ = writer.await;
                });
            }
        })
        .await;
}
