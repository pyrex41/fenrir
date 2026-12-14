(* Reusable memory-preservation bridge for the quiet setter.

   The setter's log-cell update is disjoint from the command pointer, request
   bytes, and immutable image strings.  This packages the two existing local
   preservation results so callers can carry one invariant across the setter
   and the saved-link transition.
*)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes QuietMemory EntryBuffer InputRead EntryMemory.
Open Scope Z_scope.

Definition quiet_memory_invariant (x y:Z) (m:memory) : Prop :=
  points_to_input m /\ request_buffer x y m /\ strings m.

Lemma quiet_set_level_preserves x y m v :
  quiet_memory_invariant x y m ->
  quiet_memory_invariant x y (set_level m v).
Proof.
  intros H.
  unfold quiet_memory_invariant in *.
  exact (level_preserves x y m v (proj1 H) (proj1 (proj2 H)) (proj2 (proj2 H))).
Qed.
Print Assumptions quiet_set_level_preserves.

Lemma quiet_link_preserves x y m :
  I64 x -> I64 y ->
  quiet_memory_invariant x y m ->
  quiet_memory_invariant x y (link_ram m).
Proof.
  intros X Y H.
  unfold quiet_memory_invariant in *.
  destruct H as (Pointer&Buffer&Strings).
  split.
  - exact (keep_input_pointer m Pointer).
  - split.
    + exact (proj1 (preserved_request x y m X Y Buffer)).
    + exact (save_keeps_strings m Strings).
Qed.
Print Assumptions quiet_link_preserves.

Theorem quiet_store_link_preserves x y m v :
  I64 x -> I64 y ->
  quiet_memory_invariant x y m ->
  quiet_memory_invariant x y (link_ram (set_level m v)).
Proof.
  intros X Y H.
  apply quiet_link_preserves; [exact X|exact Y|].
  apply quiet_set_level_preserves. exact H.
Qed.
Print Assumptions quiet_store_link_preserves.
