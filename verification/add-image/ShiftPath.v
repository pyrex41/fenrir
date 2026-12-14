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
Require Application.
Require Import WrapperSelect SailSite SailCheckMark.

Require Import Segment SegmentBind SiteWalk SiteReady SailReporter ShiftMath ShiftStep OutputDigit.
Definition shift_op := fragment (ranged (page_writes (Name R0))) (wrapper_word 27).

Theorem next_quotient rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A64" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  progresses regstate [shift_op]
    (fun t => ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
      sp t = sp rs /\ register_lookup R2 t = register_lookup R2 rs /\
      uint (register_lookup R0 t) = u / 2^Z.of_nat (S j) /\
      register_lookup _PC t = Ox"0000000000102A68" /\ fetched t (wrapper_word 28)) rs.
Proof.
  intros Ready Enc PC Q.
  eapply segment_step with (result:=pc_next (shift_state (clear_branch rs))).
  - intro v. unfold shift_op.
    rewrite (fragment_step _ _ _ _ (shift_state (clear_branch rs))).
    + unfold pc_after,shift_state,reset,clear_branch. simplify_regs. reflexivity.
    + unfold fetched. rewrite PC. vm_compute. reflexivity.
    + intro pc. apply shift_safe.
    + intros pc s. apply shift_step.
    + unfold shift_state,reset,clear_branch. simplify_regs. exact Enc.
  - cbn [progresses]. unfold pc_next,shift_state,reset,clear_branch.
    split;[preserve_ready;exact Ready|]. unfold sp,fetched. simplify_regs. rewrite PC.
    split;[exact Enc|]. split;[reflexivity|]. split;[reflexivity|]. split.
    + rewrite shift_value,Q. pose proof (proj2 (output_extraction u j)) as H.
      rewrite Z.shiftr_div_pow2 in H by lia. exact H.
    + split;[reflexivity|vm_compute;reflexivity].
Qed.
Print Assumptions next_quotient.
