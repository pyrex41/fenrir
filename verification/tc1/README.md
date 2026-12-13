# Remote effects across restarts and upgrades

## Reproduce the two counterexamples

Run from the repository root with Erlang/OTP and Node 22. The harness
compiles the production relay, journal and wire code with an Erlang test
peer. It starts a private Erlang VM and terminates that VM after the peer
commits. It uses no Solo5 guest.

```sh
sh harness/run-remote-effect-regress.sh --boundaries
sh harness/run-remote-effect-regress.sh
```

Both modes check that replaying key 7 returns 5 without another commit and
that the relay refuses a peer with a different signature digest. The first
command also checks the exact failure diagnostics, peer actions and caller
outcomes below. A changed trace or infrastructure failure fails this check.
The second command requires the **proposed stronger properties**. It still
exits 1. The hvt workflow runs the boundary checks on PRs and offers
`require_extended_contract` for a strict manual run.

| Probe | Observation | Contract boundary |
|---|---|---|
| Lose the VM after key 7 commits | The new relay offers `not_delivered`. Using fresh key 9 raises the cell from 5 to 10. | [Section 12.3](../../spec/tc1/EFFECTS.md#123-request-ids) identifies a request by caller and key. The [restart rule](../../spec/tc1/EFFECTS.md#127-crash-and-restart) assumes retained accepted IDs. [Section 12.9](../../spec/tc1/EFFECTS.md#129-not-covered) excludes their loss. |
| Change the peer function with the same signature | Version 2 returns 21. The caller expected 11. | [Section 12.6](../../spec/tc1/EFFECTS.md#126-the-manifest-and-refusal) checks the signature. The function version has no binding in that digest. |

These observations leave whole-VM recovery and peer behavior across
upgrades open. They do not imply two commits for the same request ID.

## TLA+ model

`RemoteEffect.tla` is a model of EFFECTS.md §12 and `supervisor/README.md`: one caller, one peer, a supervisor with a journal, and a network that can drop and duplicate. It is not a translation of `models/tc1/remote-system.shen`.

`F(version, arg) = 10*version + arg`. Reply records are indexed by request id and store the operation and argument. `everHanded` is a history variable used by `NDSound`.

The model was developed against `a89bf40`. The journal is RAM (`SupVMLoss` clears `handed` and `accepted`). Upgrade increments the peer version and does not change the signature digest.

## Run

From this directory, with `tla2tools.jar` and Java:

```sh
java -jar tla2tools.jar -workers 2 -config baseline.cfg RemoteEffect.tla
java -jar tla2tools.jar -workers 2 -config vmloss.cfg RemoteEffect.tla
java -jar tla2tools.jar -workers 2 -config upgrade.cfg RemoteEffect.tla
java -jar tla2tools.jar -workers 2 -config liveness.cfg RemoteEffect.tla
```

## What each config is expected to show

| Config | Expected |
| --- | --- |
| `baseline.cfg` | No violation. Supervisor-restart is the §12.7 step (`handed` becomes the accepted set). 2 crashes, 2 intents, 2 attempts, 1 duplicate. |
| `vmloss.cfg` | `NDSound` fails: Issue, Deliver, SupVMLoss, NotDelivered. `NoDoubleApply` fails on the longer trace that then issues a fresh key and Acts again. Comment out `NDSound` to get that trace. `PerKey` and `SingleOutcome` hold when checked on their own. |
| `upgrade.cfg` | `VersionSafe` fails: a request issued at version 1 is answered with `F` of version 2 (21 instead of 11 for argument 1). |
| `liveness.cfg` | `EventuallySettled` fails under weak fairness. `timed_out` is not a definite result, and a fair run can stop there. |

Checked at `a89bf40` with TLC (tla2tools 1.8, Java 21): baseline 137,874 distinct states, depth 24, no error; the three failure configs violate as above.
