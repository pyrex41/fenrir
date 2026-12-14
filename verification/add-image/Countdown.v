(* A bounded loop with a distinct final branch. Each iteration can
   take any permitted transition and must reach the next invariant. *)
From Coq Require Import Lists.List.
Require Import Segment SegmentBind.
Section Countdown.
Variable state : Type.
Variable body : nat -> list (transition state).
Fixpoint countdown (n:nat) : list (transition state) :=
  match n with
  | O => nil
  | S remaining => (body remaining ++ countdown remaining)%list
  end.
Variable invariant : nat -> state -> Prop.

Theorem countdown_progress n s :
  invariant n s ->
  (forall remaining t, remaining < n -> invariant (S remaining) t ->
    progresses state (body remaining) (invariant remaining) t) ->
  progresses state (countdown n) (invariant O) s.
Proof.
  revert s. induction n as [|n IH]; intros s Start Step.
  - exact Start.
  - cbn [countdown]. eapply segment_bind.
    + exact (Step n s (PeanoNat.Nat.lt_succ_diag_r n) Start).
    + intros t Inv. apply IH;[exact Inv|].
      intros k u L. apply Step. now apply PeanoNat.Nat.lt_lt_succ_r.
Qed.
End Countdown.
Print Assumptions countdown_progress.

(* Two successful exits cannot excuse a stuck choice in the last pass. *)
Definition bad_last (remaining:nat) :=
  match remaining with
  | O => partial_path
  | S _ => (fork :: nil)%list
  end.
Lemma countdown_rejects_stuck :
  ~ progresses bool (countdown bool bad_last 2) (fun t => t = true) false.
Proof.
  intros (_&All). apply (proj2 (proj2 endpoints_are_insufficient)).
  exact (All false I).
Qed.
Print Assumptions countdown_rejects_stuck.
