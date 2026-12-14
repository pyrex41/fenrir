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

Lemma end_load_same : wrapper_word 17 = wrapper_word 7.
Proof. reflexivity. Qed.
Print Assumptions end_load_same.

Lemma end_test_word pc :
  __DecodeA64 pc (wrapper_word 18) =
  SEE_guard 117 (execute_aarch64_instrs_branch_conditional_compare
    32 false (Ox"0000000000000070") 4).
Proof. replace (wrapper_word 18) with (Ox"35000384" : mword 32) by reflexivity. chain. Qed.
Print Assumptions end_test_word.

Lemma add_call_word pc :
  __DecodeA64 pc (wrapper_word 19) = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"000000000000008C")).
Proof. replace (wrapper_word 19) with (Ox"94000023" : mword 32) by reflexivity. chain. Qed.
Print Assumptions add_call_word.
