(* Derive the expected wrapper observation before consulting the local
   source interpreter. The dispatch memory is the memory parameter of
   returned_outcome on success and of reporter_end's post on overflow. *)
Require Import Link CheckedAdd AddFlag FrameBytes SailBoundaries EntryMemory
  DecimalDigits DecimalPrepared DecimalPaths.
Require DecimalImage DecimalApplication DecimalLoaded DecimalHelperReturn.
Open Scope Z_scope.

Definition pair_status x y : Z := if overflow_bit x y then 1 else 0.
Definition pair_chunks x y :=
  if overflow_bit x y then cons DecimalLoaded.prefix (cons DecimalApplication.site nil)
  else cons (decimal_output (x+y)) nil.
Definition dispatch_memory x y m :=
  if overflow_bit x y then DecimalHelperReturn.reporter_bytes (sample_layout x y) (link_ram m)
  else link_ram m.

Lemma pair_in_range x y : I64 x -> I64 y ->
  overflow_bit x y = false -> I64 (x+y).
Proof.
  intros X Y Flag.
  assert (N:~ ~ I64 (x+y)).
  { intro Bad. pose proof (proj2 (proj1 (flag_correct x y X Y)) Bad) as F.
    rewrite Flag in F. discriminate. }
  unfold I64 in *. lia.
Qed.

Theorem classified_paths x y m rs write :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y m rs ->
  observed_wrapper write x y m (pair_status x y) (pair_chunks x y) rs /\
  load 8 (dispatch_memory x y m) DecimalImage.slot =
    if overflow_bit x y then DecimalImage.message else load 8 m DecimalImage.slot.
Proof.
  intros X Y W Ready. split.
  - apply wrapper_observation;[exact X|exact Y|exact W|exact Ready|].
    unfold pair_status,pair_chunks. destruct (overflow_bit x y) eqn:F.
    + left. split;[exact (proj1 (proj1 (flag_correct x y X Y)) F)|now split].
    + right. split;[exact (pair_in_range x y X Y F)|now split].
  - unfold dispatch_memory. destruct (overflow_bit x y).
    + destruct (DecimalHelperReturn.report_frame _ _ _ (link_ram m)
        (proj1 (two_views x y))) as (_&_&_&_&_&Slot&_).
      exact Slot.
    + unfold link_ram. apply load_frame. left. change (0x108058+8 <= 0x13fff0). lia.
Qed.
Print Assumptions classified_paths.
