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
Require Import DecimalCompare DecimalNegate DecimalPair DecimalRemainder DecimalSignBit.

Lemma compared_result (x:mword 64) :
  low_word (uint x + uint (not_vec (Ox"0000000000000000" : mword 64)) +
    uint ('b"1" : mword 1)) = x.
Proof.
  rewrite slice64,word_unsigned.
  change (Z_to_bv 64 (bv_unsigned x + 18446744073709551615 + 1) = x).
  replace (bv_unsigned x + 18446744073709551615 + 1)
    with (bv_unsigned x + bv_modulus 64) by
      (change (bv_modulus 64) with 18446744073709551616;lia).
  apply bv_eq. change (bv_wrap 64 (bv_unsigned x + bv_modulus 64) = bv_unsigned x).
  rewrite bv_wrap_add_modulus_1. apply bv_wrap_small. apply bv_unsigned_in_range.
Qed.

Lemma compared_flags x rs : ge_zero (decimal_compared x rs) = bit_clear x.
Proof.
  unfold ge_zero,decimal_compared. simplify_regs. rewrite subrange_full_64.
  destruct (register_lookup PSTATE rs). cbv beta iota zeta.
  unfold AddWithCarry. cbn [snd].
  pose proof (compared_result x) as Result. unfold low_word in Result.
  change (Z.sub 64 1) with 63. rewrite Result.
  change (sint (not_vec (Ox"0000000000000000":mword 64))) with (-1).
  change (uint ('b"1":mword 1)) with 1.
  replace (sint x + -1 + 1) with (sint x) by lia. rewrite Z.eqb_refl.
  unfold bit_clear,access_vec_dec,access_mword_dec. destruct (IsZero x), (MachineWord.MachineWord.get_bit (get_word x) (MachineWord.MachineWord.Z_idx 63)),
    (Z.eqb (uint x) (uint x + uint (not_vec (Ox"0000000000000000":mword 64)) + 1)); reflexivity.
Qed.
Print Assumptions compared_flags.
