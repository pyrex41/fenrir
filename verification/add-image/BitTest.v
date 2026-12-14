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

Lemma compare_bit pc :
  __DecodeA64 pc (wrapper_word 9) = SEE_guard 21
    (undefined_bitvector (__id 32) >>= fun _ : bits 32 =>
     execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 31 32
       (Ox"00000001") 4 true true).
Proof. replace (wrapper_word 9) with (Ox"7100049F" : mword 32) by reflexivity. chain. Qed.
Print Assumptions compare_bit.
Lemma high_bit pc :
  __DecodeA64 pc (wrapper_word 10) = SEE_guard 69
    (execute_aarch64_instrs_branch_conditional_cond ('b"1000") (Ox"0000000000000090")).
Proof. replace (wrapper_word 10) with (Ox"54000488" : mword 32) by reflexivity. chain. Qed.
Print Assumptions high_bit.
