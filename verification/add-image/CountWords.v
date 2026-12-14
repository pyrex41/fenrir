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

Definition decrement n :=
  undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
  execute_aarch64_instrs_integer_arithmetic_add_sub_immediate n 64
    (Ox"0000000000000001") n true true.

Lemma bit_count_down pc :
  __DecodeA64 pc (wrapper_word 13) = SEE_guard 21 (decrement 3).
Proof. replace (wrapper_word 13) with (Ox"F1000463" : mword 32) by reflexivity. chain. Qed.
Print Assumptions bit_count_down.

Lemma pair_count_down pc :
  __DecodeA64 pc (wrapper_word 15) = SEE_guard 21 (decrement 6).
Proof. replace (wrapper_word 15) with (Ox"F10004C6" : mword 32) by reflexivity. chain. Qed.
Print Assumptions pair_count_down.
