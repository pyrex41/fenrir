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
Require Import ShiftStep.
Lemma shift_projection (x:mword 64) :
  uint (shifted_bit x) = Z.land (Z.lor (Z.shiftr (uint x) 1)
    (Z.shiftl (uint x) 63 mod 2^64)) (Z.ones 63).
Proof.
  rewrite !word_unsigned.
  change (bv_unsigned (bv_or (Z_to_bv 64 0)
    (bv_and (bv_or (Z_to_bv 64 0)
      (bv_and (bv_or (bv_shiftr x (Z_to_bv 64 1)) (bv_shiftl x (Z_to_bv 64 63)))
        (Z_to_bv 64 (-1)))) (Z_to_bv 64 (Z.ones 63)))) = Z.land (Z.lor (Z.shiftr (bv_unsigned x) 1) (Z.shiftl (bv_unsigned x) 63 mod 2^64)) (Z.ones 63)).
  rewrite !bv_or_unsigned,!bv_and_unsigned,!bv_or_unsigned,!bv_and_unsigned,
    bv_or_unsigned,bv_shiftr_unsigned,bv_shiftl_unsigned.
  change (Z.lor 0 (Z.land (Z.lor 0 (Z.land
    (Z.lor (Z.shiftr (bv_unsigned x) 1) (Z.shiftl (bv_unsigned x) 63 mod 2^64))
    (Z.ones 64))) (Z.ones 63)) = Z.land (Z.lor (Z.shiftr (bv_unsigned x) 1) (Z.shiftl (bv_unsigned x) 63 mod 2^64)) (Z.ones 63)).
  rewrite !Z.lor_0_l, <- Z.land_assoc.
  reflexivity.
Qed.
Print Assumptions shift_projection.

Lemma rotate_drop_high n x :
  0 <= n -> 0 <= x < 2^(n+1) ->
  Z.land (Z.lor (Z.shiftr x 1) (Z.shiftl x n mod 2^(n+1))) (Z.ones n) = x / 2.
Proof.
  intros N X. rewrite Z.land_lor_distr_l,!Z.land_ones by lia.
  rewrite Z.shiftr_div_pow2,Z.shiftl_mul_pow2 by lia.
  rewrite Z.pow_add_r in X |- * by lia.
  change (2^1) with 2 in *.
  rewrite (Z.mod_small (x / 2) (2^n)).
  2:{ split;[apply Z.div_pos;lia|apply Z.div_lt_upper_bound;lia]. }
  replace (2^n * 2) with (2 * 2^n) by lia.
  rewrite Z.mul_mod_distr_r by (try lia;apply Z.pow_nonzero;lia).
  rewrite Z.mod_mul by (apply Z.pow_nonzero;lia).
  apply Z.lor_0_r.
Qed.
Print Assumptions rotate_drop_high.

Theorem shift_value x : uint (shifted_bit x) = uint x / 2.
Proof.
  rewrite shift_projection. apply (rotate_drop_high 63);[lia|].
  rewrite word_unsigned. exact (bv_unsigned_in_range 64 x).
Qed.
Print Assumptions shift_value.
