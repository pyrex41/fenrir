(* The reporter spills two words immediately below the saved caller link
   and writes the location pointer to the linked eight-byte slot. *)
Require Import Link FrameBytes ResultFrame DecimalImage DecimalLoaded DecimalStrings.
Open Scope Z_scope.

Definition decimal_write_outside (m out:memory) (base:Z) :=
  forall q, (q < base \/ base + 16 <= q) ->
    (q < slot \/ slot + 8 <= q) -> out q = m q.

Theorem decimal_reporter_preserves m out base :
  decimal_strings m -> slot + 8 <= base ->
  decimal_write_outside m out base ->
  decimal_strings out /\ load 8 out (base+16) = load 8 m (base+16).
Proof.
  intros (Header&Site) High Outside. split.
  - split; intros q Q; rewrite Outside.
    + exact (Header q Q).
    + left. unfold app in Q. unfold slot in High. lia.
    + left. unfold app in Q. unfold slot. lia.
    + exact (Site q Q).
    + left. change (message <= q < message + 47) in Q.
      unfold message in Q. unfold slot in High. lia.
    + left. change (message <= q < message + 47) in Q.
      unfold message in Q. unfold slot. lia.
  - apply (load_above 8 out m (base+16)); [|lia].
    intros q Bound. apply Outside; right; lia.
Qed.
Print Assumptions decimal_reporter_preserves.
