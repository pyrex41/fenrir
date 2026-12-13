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
Definition wrapper_word n : mword 32 := Z_to_bv 32 (Application.at_op n).
Theorem check_error pc :
  __DecodeA64 pc (wrapper_word 20) =
  SEE_guard 117 (execute_aarch64_instrs_branch_conditional_compare
    64 false (Ox"000000000000003C") 1).
Proof. unfold wrapper_word,Application.at_op,Application.wrapper. chain. Qed.

Definition at_prefix rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000102A84")
  (register_set Branchtypetaken BranchType_DIR
    (register_set SEE 117 (reset rs)))).

Lemma select_error pc rs s :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = Ox"0000000000000001" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 20)) s tt <-> s = at_prefix rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite check_error. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma select_safe pc rs :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = Ox"0000000000000001" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 20)) report_writes.
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite check_error. unfold reset,report_writes. repeat check_write.
Qed.
Print Assumptions check_error.
Print Assumptions select_error.
Print Assumptions select_safe.
