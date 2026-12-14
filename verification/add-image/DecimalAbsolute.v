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
Require Import CheckedAdd AddFlag DecimalDigits DecimalSignBit DecimalFlags DecimalNegate
  DecimalCompare.

Lemma negate_word (x:mword 64) :
  uint (add_vec_int (not_vec x) 1) = (- uint x) mod 18446744073709551616.
Proof.
  rewrite !word_unsigned.
  change (bv_unsigned (bv_add (bv_not x) (Z_to_bv 64 1)) = bv_wrap 64 (- bv_unsigned x)).
  rewrite bv_add_unsigned,bv_not_unsigned,bv_wrap_add_idemp_l.
  change (bv_unsigned (Z_to_bv 64 1)) with 1. rewrite <- Z.opp_lnot.
  f_equal. lia.
Qed.

Lemma magnitude_value rs x z :
  I64 z -> uint x = z mod 18446744073709551616 ->
  register_lookup R0 rs = x ->
  uint (register_lookup R2 (magnitude_state (decimal_compared x rs))) = signed_magnitude z.
Proof.
  intros I U X. unfold magnitude_state. simplify_regs. rewrite compared_flags.
  rewrite (bit_clear_signed _ _ I U).
  unfold decimal_compared,reset. simplify_regs. rewrite X.
  unfold signed_magnitude,I64 in *. destruct (z <? 0) eqn:N; cbn [negb].
  - apply Z.ltb_lt in N. rewrite negate_word,U.
    rewrite <- (Z.mod_unique z 18446744073709551616 (-1) (z+18446744073709551616)) by lia.
    symmetry. apply (Z.mod_unique _ _ (-1)); lia.
  - apply Z.ltb_ge in N. rewrite U. apply Z.mod_small. lia.
Qed.
Print Assumptions magnitude_value.
