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

Require Import CountStep.
Lemma decrement_value x :
  0 < uint x -> uint (fst (minus_one x)) = uint x - 1.
Proof.
  intro Pos.
  pose proof (chez_0014_sum x (Ox"FFFFFFFFFFFFFFFF")) as H.
  unfold adds_sum,AddWithCarry in H. cbn [fst] in H.
  change (uint ('b"0" : mword 1)) with 0 in H. rewrite Z.add_0_r in H.
  change (uint (Ox"FFFFFFFFFFFFFFFF" : mword 64)) with 18446744073709551615 in H.
  unfold minus_one,AddWithCarry. cbn [fst].
  change (uint ('b"1" : mword 1)) with 1.
  change (uint (not_vec (Ox"0000000000000001" : mword 64))) with 18446744073709551614.
  rewrite <- Z.add_assoc. change (18446744073709551614 + 1) with 18446744073709551615.
  rewrite H. replace (uint x + 18446744073709551615) with (uint x - 1 + 1 * 2^64) by lia.
  rewrite Z.mod_add by lia. apply Z.mod_small.
  pose proof (bv_unsigned_in_range 64 x) as L.
  change (0 <= bv_unsigned x < 2^64) in L. rewrite word_unsigned in *. lia.
Qed.
Print Assumptions decrement_value.

Lemma single_bit (n:mword 1) : n = ('b"0") \/ n = ('b"1").
Proof.
  pose proof (bv_unsigned_in_range 1 n) as L.
  change (0 <= bv_unsigned n < 2) in L.
  destruct (Z.eq_dec (bv_unsigned n) 0).
  - left. apply bv_eq. assumption.
  - right. apply bv_eq. change (bv_unsigned n = 1). lia.
Qed.

Lemma zero_position (n z c v:mword 1) :
  subrange_vec_dec (concat_vec (concat_vec (concat_vec n z) c) v) 2 2 = z.
Proof.
  destruct (single_bit n) as [->| ->]; destruct (single_bit z) as [->| ->];
  destruct (single_bit c) as [->| ->]; destruct (single_bit v) as [->| ->];
  apply bv_eq;vm_compute;reflexivity.
Qed.
Print Assumptions zero_position.

Lemma zero_uint (x:mword 64) : IsZero x = Z.eqb (uint x) 0.
Proof.
  unfold IsZero. destruct (eq_vec x (zeros 64)) eqn:E.
  - apply eq_vec_true_iff in E. subst x. reflexivity.
  - destruct (Z.eqb (uint x) 0) eqn:Z;[|reflexivity].
    apply Z.eqb_eq in Z. exfalso. apply Bool.diff_false_true. rewrite <- E at 1.
    apply eq_vec_true_iff. apply bv_eq. rewrite <- word_unsigned,Z. reflexivity.
Qed.

Theorem decrement_zero x :
  0 < uint x ->
  subrange_vec_dec (snd (minus_one x)) 2 2 =
  (if Z.eqb (uint x) 1 then ('b"1") else ('b"0") : mword 1).
Proof.
  intro P. unfold minus_one, AddWithCarry. cbn [snd].
  rewrite zero_position.
  change ((if IsZero (fst (minus_one x)) then ('b"1") else ('b"0") : mword 1) =
    (if Z.eqb (uint x) 1 then ('b"1") else ('b"0") : mword 1)).
  rewrite zero_uint, decrement_value by assumption.
  replace (Z.eqb (uint x - 1) 0) with (Z.eqb (uint x) 1) by
    (destruct (Z.eqb_spec (uint x) 1), (Z.eqb_spec (uint x - 1) 0);congruence || lia).
  reflexivity.
Qed.
Print Assumptions decrement_zero.
