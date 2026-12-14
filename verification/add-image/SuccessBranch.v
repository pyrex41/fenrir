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
Definition fallthrough rs := register_set SEE 117 (reset rs).
Lemma success_step pc rs s :
  user_branch rs -> register_lookup R1 rs = Ox"0000000000000000" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 20)) s tt <-> s = fallthrough rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) Flag.
  rewrite check_error. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma success_safe pc rs :
  user_branch rs -> register_lookup R1 rs = Ox"0000000000000000" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 20)) (cons (Name SEE) nil).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) Flag.
  rewrite check_error. unfold reset. repeat check_write.
Qed.
Print Assumptions success_step.
Print Assumptions success_safe.
