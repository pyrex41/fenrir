(* The decimal formatter's TBZ X6,#63 at wrapper index 33. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z
  bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalFetch DecimalWrapper FormatBranch.

Lemma decimal_sign_word pc :
  __DecodeA64 pc (decimal_word 33) =
  SEE_guard 1010 (decode_tbz_aarch64_instrs_branch_conditional_test
    (slice (decimal_word 33) 0 5)
    (slice (decimal_word 33) 5 14)
    (slice (decimal_word 33) 19 5)
    (slice (decimal_word 33) 24 1)
    (slice (decimal_word 33) 31 1)).
Proof.
  replace (decimal_word 33) with (Ox"B6F80066" : mword 32) by reflexivity.
  chain.
Qed.
Print Assumptions decimal_sign_word.
