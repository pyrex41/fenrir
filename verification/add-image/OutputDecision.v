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
Require Import FormatBranch CountMath SailPrefix.
Lemma test_remaining_correct x n :
  uint x = Z.of_nat n ->
  test_remaining x = negb (Nat.eqb n 0).
Proof.
  intro H. unfold test_remaining. rewrite subrange_full_64,zero_uint,H.
  destruct n;reflexivity.
Qed.
Print Assumptions test_remaining_correct.
Definition output_again (again:bool) rs last :=
  fragment (strict (if again then report_writes else cons (Name SEE) nil))
    (wrapper_word 28) rs last.

Lemma output_again_iff again rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A68" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  test_remaining (register_lookup R2 rs) = again ->
  (output_again again rs last <->
    last = pc_after (format_result again (clear_branch rs))).
Proof.
  intros U P E Test. unfold output_again. apply fragment_step.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply format_branch_safe; unfold clear_branch,user_branch; simplify_regs; assumption.
  - intros pc s. apply format_branch_step; unfold clear_branch,user_branch; simplify_regs; assumption.
  - destruct again; unfold format_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions output_again_iff.
