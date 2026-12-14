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
Require Import FormatBranchWord.
Definition test_remaining (x:mword 64) :=
  Bool.eqb (IsZero (autocast (T:=mword) (subrange_vec_dec x (64 - 1) 0) : mword 64)) false.

Definition format_result (again:bool) rs :=
  let r := register_set SEE 117 (reset rs) in
  if again then
    register_set __BranchTaken true
    (register_set _PC (Ox"0000000000102A54")
    (register_set Branchtypetaken BranchType_DIR r))
  else r.

Lemma format_branch_safe pc rs (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A68" ->
  test_remaining (register_lookup R2 rs) = again ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 28))
    (if again then report_writes else cons (Name SEE) nil).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite format_branch. unfold reset,report_writes. unfold test_remaining in Test.
  destruct again; repeat check_write.
  all: sx_cbn; rewrite Test; repeat check_write.
Qed.

Lemma format_branch_step pc rs s (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A68" ->
  test_remaining (register_lookup R2 rs) = again ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 28)) s tt <-> s = format_result again rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite format_branch. unfold reset. unfold test_remaining in Test.
  destruct again; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions format_branch_safe.
Print Assumptions format_branch_step.
