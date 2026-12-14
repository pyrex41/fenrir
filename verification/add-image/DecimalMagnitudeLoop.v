Require Import Link CheckedAdd AddFlag FrameBytes DecimalDigits DecimalFrame DecimalInduction.
Require Import SailStdpp.Base armv9_types armv9 SiteWalk DecimalCommit DecimalTurn DecimalLoop.
Require Import CallerRead ResultStore.
Import Defs.
Open Scope Z_scope.

Lemma allocated_suffix initial ram p bs :
  suffix_frame initial ram buffer_end p bs ->
  (List.length bs <= 20)%nat ->
  uint caller_slot - 32 <= p <= uint caller_slot /\
  forall a, a < uint caller_slot - 32 \/ uint caller_slot <= a ->
    ram a = initial a.
Proof.
  intros (Size&_&Outside) Bound. unfold buffer_end,result_base in *.
  split; [lia|]. intros a H. apply Outside. lia.
Qed.

Lemma digit_budget k n suffix bs :
  store_digits k n suffix = Some bs ->
  (List.length bs <= k + List.length suffix)%nat.
Proof.
  revert n suffix. induction k as [|k IH]; intros n suffix D; [discriminate|].
  cbn [store_digits] in D. destruct (n / 10 =? 0).
  - injection D as <-. cbn [List.length]. lia.
  - apply IH in D. cbn [List.length] in D. lia.
Qed.

Theorem magnitude_loop z ram rs :
  I64 z ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = digit_pc true ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  uint (register_lookup R5 rs) = uint caller_slot ->
  uint (register_lookup SP_EL0 rs) = uint caller_slot - 32 ->
  uint (register_lookup R2 rs) = signed_magnitude z ->
  exists bs,
    (if z <? 0 then 45::bs else bs) = decimal_output z /\
    (List.length bs <= 19)%nat /\
    terminates loop_state body_step take_loop
      (finished_digits ram (register_lookup R6 rs) bs) (rs,ram).
Proof.
  intros I R E P T C Stack V. pose proof (format_signed_exact z I) as Exact.
  unfold format_signed in Exact.
  destruct (store_digits 19 (signed_magnitude z) []) as [bs|] eqn:D; [|discriminate].
  injection Exact as Bytes. exists bs. split; [exact Bytes|]. split.
  - exact (digit_budget _ _ _ _ D).
  - eapply loop_complete; [apply signed_magnitude_nonnegative|exact D|].
    unfold looping,loop_at. cbn [fst snd].
    split; [exact R|]. split; [exact E|]. split; [exact P|].
    split; [exact T|]. split; [reflexivity|]. split; [exact V|].
    split; [exact Stack|]. rewrite C. unfold suffix_frame,buffer_end,result_base. cbn [List.length].
    split; [lia|]. split; [intros i H;lia|auto].
Qed.
Print Assumptions magnitude_loop.
