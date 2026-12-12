# Cancellable acceptance waits, fenrir-wait/1

Development contract for P4. This composes the [accepted-job transaction](ACCEPTED_JOB.md) with a volatile response waiter at the host boundary. It leaves existing image schemas and the frontend refusal of mixed task and durable effects in force. An ordinary native worker still receives a durable request. No transaction body may yield to a client task.

## Identities and observations

An attempt has a fresh, unforgeable host reference and a single owner. An authenticated submission has tenant T, request key K and digest D. The adapter has already validated the binding of the digest to the payload. The durable key is (T,K). An attempt reference is never a durable key or a tenant credential. The observation consists of waiter ownership, dispatch, the durable records after each atomic transaction, and ordered replies delivered to each owner. The pre-existing privileged outbox describes computed results. Outbox membership alone does not mean the owner saw the reply.

| Transition | Precondition | Change |
|---|---|---|
| Register | Fresh attempt, live caller | Install a monitored waiter with the request. No worker has the request yet. |
| Dispatch | Registered waiter, caller authorized for T | Hand the request to a worker at most once. Dispatch and cancellation of this registration are serialized. |
| Cancel or owner death | Waiting attempt | Remove the waiter and its monitor. Before dispatch also discard the request. After dispatch the worker may finish. Cancellation gives no rollback guarantee. |
| Commit | Dispatched attempt | Apply exactly one A1 submit step. Atomically install the report, pending job, receipt and retry record for a new key. An identical retry reads the original receipt. A different D returns conflict without a write. No other tenant changes. |
| Deliver | A committed response for this attempt and its live waiter | Consume the waiter and deliver exactly one reply. If delivery wins a race, subsequent cancellation reports that the wait is already over. If cancellation wins, the result is discarded for this attempt. |
| Late or duplicate delivery | Missing or already consumed waiter | No observation at the caller. Never look up a new waiter by durable key. |
| Kill worker, lose reply or restart | Any phase | A definitely undispatched request has no effect. A dispatched request without a known decision may have committed. A lost result is indeterminate to a remaining waiter. Consume that waiter upon reporting failure. A host restart drops all volatile state. Persistent records survive. |
| Retry | Fresh attempt, independently authorized | Use the same T, K and D to converge to one committed receipt. Retry may overlap an older dispatched worker. Each commit is serialized per store. |

An acknowledged cancel removes the response route. It cannot retract a message whose delivery already won. No reply to a *different* attempt can complete this wait. A worker crash before the database decision can be linearized on either side of the atomic step if the database may still commit. A known busy or definitely aborted transaction has no write. Timeouts and missing acknowledgments never establish rollback.

## Checks required before promotion

Enumerate bounded histories independently in Shen and Maude and compare labeled observations, including terminal states and intermediate ownership. Reuse the authoritative Shen submit transition. Cover pre-dispatch cancellation, both commit orders, cancellation before and after reply, duplicate and late replies crossing a retry, post-commit crash, tenant separation and changed digest. Delete deduplication, skip cleanup and send a reply before commit in separate negative controls. Check a lost receipt followed by two jobs as a synthesis query. Preserve UNKNOWN on exhaustion.

Replay the difficult histories through OTP, SQLite and both native adapters. Check the database after restart, the original receipt IDs, waiter count and caller mailbox. Name scheduling and availability assumptions. A finite campaign can show agreement for the explored histories only. Eventual completion assumes a live retrying owner, fair scheduling, eventual worker availability and eventual successful durable storage. This contract makes no exactly-once claim about external job side effects or network delivery.
