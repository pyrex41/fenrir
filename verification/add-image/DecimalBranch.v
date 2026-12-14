(* The decimal formatter's CBNZ X2 at wrapper index 32. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z
  bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalFetch DecimalWrapper FormatBranch.

Lemma decimal_branch_word pc :
  __DecodeA64 pc (decimal_word 32) =
  SEE_guard 117 (execute_aarch64_instrs_branch_conditional_compare
    64 false (Ox"FFFFFFFFFFFFFFEC") 2).
Proof.
  replace (decimal_word 32) with (Ox"B5FFFF62" : mword 32) by reflexivity.
  chain.
Qed.
Print Assumptions decimal_branch_word.

Definition decimal_branch_result (again:bool) rs :=
  let r := register_set SEE 117 (reset rs) in
  if again then
    register_set __BranchTaken true
    (register_set _PC (Ox"0000000000102A64")
    (register_set Branchtypetaken BranchType_DIR r))
  else r.

Lemma decimal_branch_safe pc rs (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A78" ->
  test_remaining (register_lookup R2 rs) = again ->
  exact_writes (reset rs) (__DecodeA64 pc (decimal_word 32))
    (if again then report_writes else cons (Name SEE) nil).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite decimal_branch_word. unfold reset,report_writes. unfold test_remaining in Test.
  destruct again; repeat check_write.
  all: sx_cbn; rewrite Test; repeat check_write.
Qed.

Lemma decimal_branch_step pc rs s (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A78" ->
  test_remaining (register_lookup R2 rs) = again ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 32)) s tt <-> s = decimal_branch_result again rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite decimal_branch_word. unfold reset. unfold test_remaining in Test.
  destruct again; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions decimal_branch_safe.
Print Assumptions decimal_branch_step.

Definition decimal_branch_instr rs last :=
  let again := test_remaining (register_lookup R2 rs) in
  decimal_fragment (strict (if again then report_writes else cons (Name SEE) nil))
    (decimal_word 32) rs last.

Lemma decimal_branch_loaded rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A78" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_branch_instr rs last <->
    last = pc_after (decimal_branch_result (test_remaining (register_lookup R2 rs))
      (clear_branch rs))).
Proof.
  intros U P E. unfold decimal_branch_instr. apply decimal_fragment_step.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_branch_safe; unfold clear_branch,user_branch; simplify_regs; auto.
  - intros pc s. apply decimal_branch_step; unfold clear_branch,user_branch; simplify_regs; auto.
  - destruct (test_remaining _); unfold decimal_branch_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions decimal_branch_loaded.
