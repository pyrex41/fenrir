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
Require Import CountMath CheckedAdd AddFlag.

Definition bit_clear (x:mword 64) :=
  eq_vec (vec_of_bits (cons (access_vec_dec x 63) nil) : mword 1) ('b"0").

Lemma bit_clear_test x :
  bit_clear x = negb (Z.testbit (bv_unsigned x) 63).
Proof.
  unfold bit_clear,access_vec_dec,access_mword_dec.
  change (eq_vec (vec_of_bits (cons (bitU_of_bool (Z.testbit (bv_unsigned x) 63)) nil)
     : mword 1) ('b"0") = negb (Z.testbit (bv_unsigned x) 63)).
  destruct (Z.testbit _ _); reflexivity.
Qed.

Lemma bit_clear_signed x z :
  I64 z -> uint x = z mod 18446744073709551616 ->
  bit_clear x = negb (z <? 0).
Proof.
  intros I U. rewrite bit_clear_test, <- word_unsigned, U.
  f_equal. apply Z.b2z_inj. rewrite Z.testbit_spec' by lia.
  replace (2^63) with 9223372036854775808 by reflexivity.
  unfold I64 in I. destruct (z <? 0) eqn:S.
  - apply Z.ltb_lt in S.
    rewrite <- (Z.mod_unique z 18446744073709551616 (-1)
      (z + 18446744073709551616)) by lia.
    rewrite <- (Z.div_unique (z+18446744073709551616) 9223372036854775808 1 (z+9223372036854775808)) by lia. reflexivity.
  - apply Z.ltb_ge in S. rewrite (Z.mod_small z 18446744073709551616) by lia.
    rewrite Z.div_small by lia. reflexivity.
Qed.
Print Assumptions bit_clear_signed.
