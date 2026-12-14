(* Compose the successful option dispatch with the decimal formatter entry.
   The dispatch branch is the false/error-code branch.  [pc_after] is the
   first formatter state, so the formatter theorem starts only after the
   dispatch transition has been accounted for. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import Link CheckedAdd AddFlag DecimalDigits FrameBytes CallerRead SailReporter
  RuntimeReturn ResultFrame Segment SegmentBind SiteReady SiteWalk ClearValue
  DecimalCursor DecimalCount DecimalLoop DecimalInduction DecimalSelect DecimalEntry
  DecimalFormatted DecimalReturn DecimalObserve DecimalReleaseSteps DecimalReleasePath
  DecimalQuietWrapper.
Require DecimalApplication.

Require Import SailSite DecimalDispatch DecimalSuccess.

Open Scope Z.

Theorem decimal_success_dispatch write z rs ram :
  DecimalApplication.full_write write -> I64 z ->
  user_branch rs ->
  register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = error_word false ->
  uint (register_lookup R0 rs) = z mod 18446744073709551616 ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup SP_EL0 rs = caller_slot ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  ready_at rs ->
  exists last,
    dispatch rs last /\
    last = pc_after (dispatch_state false (clear_branch rs)) /\
    ((exists first, enter_digits last first) /\
     forall first, enter_digits last first ->
       terminates loop_state body_step take_loop
         (finish_zero write z ram) (first,ram)).
Proof.
  intros W I User PC Flag Value Enc SP Link Ready.
  set (s := dispatch_state false (clear_branch rs)).
  set (last := pc_after s).
  assert (D : dispatch rs last).
  { apply (proj2 (dispatch_loaded rs false last User PC Flag Enc)). reflexivity. }
  assert (ReadyS : ready_at last).
  { unfold last,s,dispatch_state,reset,clear_branch.
    unfold pc_after. simplify_regs. unfold pc_next.
    preserve_ready. exact Ready. }
  assert (EncS : register_lookup __ThisInstrEnc last = __A64).
  { unfold last,s,dispatch_state,reset,clear_branch.
    unfold pc_after. simplify_regs. unfold pc_next.
    simplify_regs. exact Enc. }
  assert (PCS : register_lookup _PC last = Ox"0000000000102A4C").
  { unfold last,s,dispatch_state,reset,clear_branch.
    unfold pc_after. simplify_regs. unfold pc_next.
    simplify_regs. rewrite PC. reflexivity. }
  assert (R0S : uint (register_lookup R0 last) =
      z mod 18446744073709551616).
  { unfold last,s,dispatch_state,reset,clear_branch.
    unfold pc_after. simplify_regs. unfold pc_next.
    simplify_regs. exact Value. }
  assert (SPS : register_lookup SP_EL0 last = caller_slot).
  { unfold last,s,dispatch_state,reset,clear_branch.
    unfold pc_after. simplify_regs. unfold pc_next.
    simplify_regs. exact SP. }
  destruct (decimal_success write z last ram W I R0S ReadyS EncS PCS SPS Link)
    as [Enter Every].
  exists last. split; [exact D|]. split; [reflexivity|].
  exact (conj Enter Every).
Qed.

Print Assumptions decimal_success_dispatch.
