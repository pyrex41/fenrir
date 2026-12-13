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
Require Import ScanBranch ScanIncrement.
From Coq Require Import Lia.

Lemma test_byte_correct (x:mword 64) :
  0 <= uint x < 256 ->
  test_byte x = negb (Z.eqb (uint x) 0).
Proof.
  intros Range.
  assert (Low: bv_unsigned (bv_extract 0 32 x) = uint x).
  { rewrite bv_extract_unsigned, <- word_unsigned.
    change (bv_wrap 32 (Z.shiftr (uint x) 0) = uint x).
    rewrite Z.shiftr_0_r. apply bv_wrap_small.
    change (0 <= uint x < 4294967296). lia. }
  unfold test_byte,IsZero.
  change (Bool.eqb (eq_vec (bv_extract 0 32 x : mword 32) (zeros 32)) false = negb (Z.eqb (uint x) 0)).
  destruct (eq_vec (bv_extract 0 32 x : mword 32) (zeros 32)) eqn:E.
  - apply eq_vec_true_iff in E. rewrite E in Low. rewrite <- Low. reflexivity.
  - destruct (Z.eqb (uint x) 0) eqn:Z;[|reflexivity].
    apply Z.eqb_eq in Z. exfalso. apply Bool.diff_false_true. rewrite <- E at 1.
    apply eq_vec_true_iff. apply bv_eq. etransitivity;[exact Low|]. rewrite Z. reflexivity.
Qed.
Print Assumptions test_byte_correct.

Definition decide_again (again:bool) rs last :=
  fragment (strict (if again then report_writes else cons (Name SEE) nil))
    (wrapper_word 43) rs last.

Lemma decide_iff again rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AA4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  test_byte (register_lookup R2 rs) = again ->
  (decide_again again rs last <->
    last = pc_after (branch_result again (clear_branch rs))).
Proof.
  intros U P E Test. unfold decide_again. apply fragment_step.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply scan_safe; unfold clear_branch,user_branch; simplify_regs; assumption.
  - intros pc s. apply scan_step; unfold clear_branch,user_branch; simplify_regs; assumption.
  - destruct again; unfold branch_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions decide_iff.
