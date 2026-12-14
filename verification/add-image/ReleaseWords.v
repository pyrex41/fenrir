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
Require Import ClearValue.
Lemma release_buffer_word pc : __DecodeA64 pc (wrapper_word 32) =
  SEE_guard 18 (addi 31 (Ox"0000000000000040") 31).
Proof. replace (wrapper_word 32) with (Ox"910103FF" : mword 32) by reflexivity. chain. Qed.
Lemma return_zero_word : wrapper_word 33 = wrapper_word 3.
Proof. reflexivity. Qed.
Lemma join_exit_word pc : __DecodeA64 pc (wrapper_word 34) =
  SEE_guard 67 (execute_aarch64_instrs_branch_unconditional_immediate
    BranchType_DIR (Ox"0000000000000034")).
Proof. replace (wrapper_word 34) with (Ox"1400000D" : mword 32) by reflexivity. chain. Qed.
Print Assumptions release_buffer_word.
Print Assumptions return_zero_word.
Print Assumptions join_exit_word.
