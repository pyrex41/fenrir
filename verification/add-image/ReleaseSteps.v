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
Require Import ReleaseWords.
Definition released rs :=
  register_set SP_EL0 (adds_sum (register_lookup SP_EL0 rs) (Ox"0000000000000040"))
    (register_set SEE 18 (reset rs)).
Lemma release_step pc rs s : sp0 rs ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 32)) s tt <-> s = released rs).
Proof.
  unfold sp0. intro SP. rewrite release_buffer_word. unfold addi,released,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Lemma release_safe pc rs : sp0 rs ->
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 32)) restore_writes.
Proof. unfold sp0. intro SP. rewrite release_buffer_word. unfold addi,reset,restore_writes. permit. Qed.
Print Assumptions release_step.
Print Assumptions release_safe.
Definition to_exit rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000102AB4")
  (register_set Branchtypetaken BranchType_DIR
    (register_set SEE 67 (reset rs)))).
Definition exit_changes := cons (Name SEE) (cons (Name Branchtypetaken)
  (cons (Name _PC) (cons (Name __BranchTaken) nil))).

Lemma exit_jump_step pc rs s :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A80" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 34)) s tt <-> s = to_exit rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite join_exit_word. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma exit_jump_safe pc rs :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A80" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 34)) exit_changes.
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite join_exit_word. unfold reset,exit_changes. repeat check_write.
Qed.
Print Assumptions exit_jump_step.
Print Assumptions exit_jump_safe.
