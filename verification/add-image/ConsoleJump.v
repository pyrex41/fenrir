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
Require Import ConsoleWords.
Definition to_write rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"000000000010298C")
  (register_set Branchtypetaken BranchType_DIR
    (register_set SEE 67 (reset rs)))).
Definition write_changes := cons (Name SEE) (cons (Name Branchtypetaken)
  (cons (Name _PC) (cons (Name __BranchTaken) nil))).

Lemma write_jump_step pc rs s :
  user_branch rs -> register_lookup _PC rs = Ox"00000000001022AC" ->
  (sexec (reset rs) (__DecodeA64 pc (console_word 3)) s tt <-> s = to_write rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite console_jump. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma write_jump_safe pc rs :
  user_branch rs -> register_lookup _PC rs = Ox"00000000001022AC" ->
  exact_writes (reset rs) (__DecodeA64 pc (console_word 3)) write_changes.
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite console_jump. unfold reset,write_changes. repeat check_write.
Qed.
Print Assumptions write_jump_step.
Print Assumptions write_jump_safe.
