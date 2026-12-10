use axum::{
    extract::{DefaultBodyLimit, Path, Request, State},
    http::{header, StatusCode, Version},
    middleware::{self, Next},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use serde::{Deserialize, Serialize};
use std::sync::{Arc, RwLock};
use tokio::net::TcpListener;

struct Store {
    slots: [Option<i64>; 64],
    count: i64,
    total: i64,
    requests: i64,
    client999_used: i64,
}

impl Default for Store {
    fn default() -> Self {
        Self {
            slots: [None; 64],
            count: 0,
            total: 0,
            requests: 0,
            client999_used: 0,
        }
    }
}

type SharedState = Arc<RwLock<Store>>;

#[derive(Deserialize)]
struct OrderReq {
    id: i64,
    amount: i64,
}

#[derive(Serialize)]
struct OrderResp {
    id: i64,
    amount: i64,
}

#[derive(Serialize)]
struct DeletedResp {
    deleted: i64,
}

#[derive(Serialize)]
struct StatsResp {
    orders: i64,
    total: i64,
    requests: i64,
}

#[derive(Serialize)]
struct HealthResp {
    status: &'static str,
}

#[derive(Serialize)]
struct ErrorResp {
    error: &'static str,
}

async fn auth_middleware(req: Request, next: Next) -> Response {
    let authed = req
        .headers()
        .get(header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .map(|s| s.eq_ignore_ascii_case("Bearer secret-token"))
        .unwrap_or(false);
    if !authed {
        return (
            StatusCode::UNAUTHORIZED,
            Json(ErrorResp {
                error: "unauthorized",
            }),
        )
            .into_response();
    }
    next.run(req).await
}

async fn rate_limit_middleware(
    State(state): State<SharedState>,
    req: Request,
    next: Next,
) -> Response {
    let cid: i64 = req
        .headers()
        .get("x-client-id")
        .and_then(|v| v.to_str().ok())
        .and_then(|s| s.trim().parse().ok())
        .unwrap_or(0);
    if cid == 999 {
        let mut s = state.write().unwrap();
        if s.client999_used >= 3 {
            return (
                StatusCode::TOO_MANY_REQUESTS,
                Json(ErrorResp {
                    error: "rate_limited",
                }),
            )
                .into_response();
        }
        s.client999_used += 1;
    }
    next.run(req).await
}

async fn health(State(state): State<SharedState>) -> Json<HealthResp> {
    state.write().unwrap().requests += 1;
    Json(HealthResp { status: "ok" })
}

async fn stats(State(state): State<SharedState>) -> Json<StatsResp> {
    let mut s = state.write().unwrap();
    s.requests += 1;
    Json(StatsResp {
        orders: s.count,
        total: s.total,
        requests: s.requests,
    })
}

async fn create_order(
    State(state): State<SharedState>,
    payload: Result<Json<OrderReq>, axum::extract::rejection::JsonRejection>,
) -> Response {
    let req = match payload {
        Ok(Json(r)) => r,
        Err(err) => {
            let status = match err {
                axum::extract::rejection::JsonRejection::MissingJsonContentType(_) => {
                    StatusCode::UNSUPPORTED_MEDIA_TYPE
                }
                axum::extract::rejection::JsonRejection::BytesRejection(ref b)
                    if b.status() == StatusCode::PAYLOAD_TOO_LARGE =>
                {
                    StatusCode::PAYLOAD_TOO_LARGE
                }
                _ => StatusCode::BAD_REQUEST,
            };
            return (
                status,
                Json(ErrorResp {
                    error: "bad_request",
                }),
            )
                .into_response();
        }
    };
    let mut s = state.write().unwrap();
    s.requests += 1;
    if req.id < 0 || req.id >= 64 {
        return (
            StatusCode::BAD_REQUEST,
            Json(ErrorResp {
                error: "bad_request",
            }),
        )
            .into_response();
    }
    let idx = req.id as usize;
    match s.slots[idx] {
        None => {
            s.slots[idx] = Some(req.amount);
            s.count += 1;
            s.total += req.amount;
        }
        Some(prev) => {
            s.slots[idx] = Some(req.amount);
            s.total += req.amount - prev;
        }
    }
    (
        StatusCode::CREATED,
        Json(OrderResp {
            id: req.id,
            amount: req.amount,
        }),
    )
        .into_response()
}

async fn get_order(State(state): State<SharedState>, Path(id): Path<i64>) -> Response {
    let mut s = state.write().unwrap();
    s.requests += 1;
    if !(0..64).contains(&id) {
        return (
            StatusCode::NOT_FOUND,
            Json(ErrorResp { error: "not_found" }),
        )
            .into_response();
    }
    match s.slots[id as usize] {
        Some(amount) => (StatusCode::OK, Json(OrderResp { id, amount })).into_response(),
        None => (
            StatusCode::NOT_FOUND,
            Json(ErrorResp { error: "not_found" }),
        )
            .into_response(),
    }
}

async fn delete_order(State(state): State<SharedState>, Path(id): Path<i64>) -> Response {
    let mut s = state.write().unwrap();
    s.requests += 1;
    if !(0..64).contains(&id) {
        return (
            StatusCode::NOT_FOUND,
            Json(ErrorResp { error: "not_found" }),
        )
            .into_response();
    }
    match s.slots[id as usize].take() {
        Some(prev) => {
            s.count -= 1;
            s.total -= prev;
            (StatusCode::OK, Json(DeletedResp { deleted: id })).into_response()
        }
        None => (
            StatusCode::NOT_FOUND,
            Json(ErrorResp { error: "not_found" }),
        )
            .into_response(),
    }
}

async fn fallback(State(state): State<SharedState>) -> Response {
    state.write().unwrap().requests += 1;
    (
        StatusCode::NOT_FOUND,
        Json(ErrorResp { error: "not_found" }),
    )
        .into_response()
}

async fn require_host_http11(req: Request, next: Next) -> Response {
    if req.version() == Version::HTTP_11 && !req.headers().contains_key(header::HOST) {
        return (
            StatusCode::BAD_REQUEST,
            Json(ErrorResp {
                error: "bad_request",
            }),
        )
            .into_response();
    }
    next.run(req).await
}

fn main() {
    let mut args = std::env::args().skip(1);
    let port: u16 = args
        .next()
        .and_then(|s| s.parse().ok())
        .unwrap_or(0);
    let workers: usize = args
        .next()
        .and_then(|s| s.parse().ok())
        .unwrap_or(1);

    let rt = if workers <= 1 {
        tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap()
    } else {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(workers)
            .enable_all()
            .build()
            .unwrap()
    };

    rt.block_on(async move {
        let state: SharedState = Arc::new(RwLock::new(Store::default()));

        let protected = Router::new()
            .route("/orders", post(create_order))
            .route("/orders/{id}", get(get_order).delete(delete_order))
            .layer(middleware::from_fn_with_state(
                state.clone(),
                rate_limit_middleware,
            ))
            .layer(middleware::from_fn(auth_middleware));

        let app = Router::new()
            .route("/health", get(health))
            .route("/stats", get(stats))
            .merge(protected)
            .fallback(fallback)
            .layer(middleware::from_fn(require_host_http11))
            .layer(DefaultBodyLimit::max(8192))
            .with_state(state);

        let listener = TcpListener::bind(("127.0.0.1", port)).await.unwrap();
        let addr = listener.local_addr().unwrap();
        eprintln!("listening {}", addr);
        axum::serve(listener, app).await.unwrap();
    });
}
