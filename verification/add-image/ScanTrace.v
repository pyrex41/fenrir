(* Terminal-state composition for a nondeterministic scan. *)
Require Import Link ScanTotal.
Section Consequences.
Variable state : Type.
Variable step : state -> Z -> bool -> state -> Prop.
Variable P Q : state -> Prop.

Inductive run_scan : state -> list Z -> state -> Prop :=
| Stopped s b t : step s b false t -> run_scan s [b] t
| Continued s b t trace u :
    step s b true t -> run_scan t trace u -> run_scan s (b::trace) u.

Lemma scan_postcondition s trace :
  all_scans state step P s trace ->
  (forall t, P t -> Q t) -> all_scans state step Q s trace.
Proof.
  revert s. induction trace as [|b bs IH]; intros s H Post;[contradiction|].
  destruct H as (Progress&All). split;[exact Progress|].
  intros x again t K. destruct (All _ _ _ K) as (->&Rest).
  split;[reflexivity|]. destruct again.
  - exact (IH t Rest Post).
  - destruct Rest as (->&D). split;[reflexivity|now apply Post].
Qed.

Lemma scan_exists s trace :
  all_scans state step P s trace -> exists t, run_scan s trace t /\ P t.
Proof.
  revert s. induction trace as [|b bs IH]; intros s H;[contradiction|].
  destruct H as ((x&again&t&Step)&All).
  destruct (All _ _ _ Step) as (->&Rest). destruct again.
  - destruct (IH t Rest) as (u&Path&Exit). exists u. split;[eapply Continued;eassumption|exact Exit].
  - destruct Rest as (->&Exit). exists t. split;[now apply Stopped|exact Exit].
Qed.

Lemma scan_unique_trace s trace t :
  run_scan s trace t ->
  forall expected, all_scans state step P s expected -> trace = expected /\ P t.
Proof.
  intro Run. induction Run;intros [|x xs] All;try contradiction.
  - destruct (proj2 All _ _ _ H) as (->&->&Exit). auto.
  - destruct (proj2 All _ _ _ H) as (->&Rest).
    destruct (IHRun _ Rest) as (->&Exit). auto.
Qed.
End Consequences.
Print Assumptions scan_postcondition.
Print Assumptions scan_exists.
Print Assumptions scan_unique_trace.
