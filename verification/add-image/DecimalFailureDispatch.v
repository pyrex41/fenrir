(* Compose the overflowing option dispatch with the diagnostic entry. *)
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
  DecimalQuietWrapper DecimalFailureExit.
Require Import SailSite DecimalDispatch.

Theorem decimal_failure_dispatch rs :
  user_branch rs ->
  register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = error_word true ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  ready_at rs ->
  (exists last, dispatch rs last) /\
  forall last, dispatch rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    sp last = sp rs /\ register_lookup _PC last = Ox"0000000000102AA4".
Proof.
  intros User PC Flag Enc Ready.
  pose proof (fun t => dispatch_loaded rs true t User PC Flag Enc) as D.
  split;[eexists;apply D;reflexivity|].
  intros last H. apply D in H. subst last.
  unfold pc_after,dispatch_state,reset,clear_branch,sp. simplify_regs.
  split;[preserve_ready;exact Ready|].
  simplify_regs. exact (conj Enc (conj eq_refl eq_refl)).
Qed.
Print Assumptions decimal_failure_dispatch.
