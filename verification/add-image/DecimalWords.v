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
Require DecimalWrapper.

Definition decimal_word n : mword 32 := Z_to_bv 32 (DecimalWrapper.at_op n).

Lemma magnitude_word pc :
  __DecodeA64 pc (decimal_word 26) =
  SEE_guard 190 (decode_csneg_aarch64_instrs_integer_conditional_select
    ('b"00010") ('b"00000") ('b"1") ('b"1010") ('b"00000") ('b"1") ('b"1")).
Proof. replace (decimal_word 26) with (Ox"DA80A402" : mword 32) by reflexivity. chain. Qed.

Lemma quotient_word pc :
  __DecodeA64 pc (decimal_word 27) =
  SEE_guard 782 (decode_udiv_aarch64_instrs_integer_arithmetic_div
    ('b"00011") ('b"00010") ('b"0") ('b"00100") ('b"1")).
Proof. replace (decimal_word 27) with (Ox"9AC40843" : mword 32) by reflexivity. chain. Qed.

Lemma remainder_word pc :
  __DecodeA64 pc (decimal_word 28) =
  SEE_guard 691 (decode_msub_aarch64_instrs_integer_arithmetic_mul_uniform_add_sub
    ('b"00001") ('b"00011") ('b"00010") ('b"1") ('b"00100") ('b"1")).
Proof. replace (decimal_word 28) with (Ox"9B048861" : mword 32) by reflexivity. chain. Qed.

Print Assumptions magnitude_word.
Print Assumptions quotient_word.
Print Assumptions remainder_word.
