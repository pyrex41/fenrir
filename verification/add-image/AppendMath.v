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

Require Import Link CheckedAdd AddFlag Call Request ParserGap AppendStep.

Lemma shift_prefix (x:mword 64) :
  uint x < 2^63 -> uint (shiftl x 1) = Z.shiftl (uint x) 1.
Proof.
  intro H. unfold shiftl, with_word. cbn.
  unfold MachineWord.MachineWord.logical_shift_left, MachineWord.MachineWord.N_to_word.
  cbn. rewrite !word_unsigned, bv_shiftl_unsigned.
  change (bv_unsigned (Z_to_bv 64 1)) with 1.
  apply bv_wrap_small. rewrite Z.shiftl_mul_pow2 by lia.
  rewrite word_unsigned in H. pose proof (bv_unsigned_in_range 64 x) as X. change (0 <= bv_unsigned x < 2^64) in X.
  change (0 <= bv_unsigned x * 2 < 2^64). lia.
Qed.
Print Assumptions shift_prefix.

Theorem append_gap pc rs s k a b :
  0 <= k < 64 -> 0 <= a < 2^k -> (b = 0 \/ b = 1) ->
  uint (register_lookup R0 rs) = a -> uint (register_lookup R4 rs) = b ->
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 11)) s tt ->
  let v := uint (register_lookup R0 s) in
  v = 2*a+b /\ 0 <= v < 2^(k+1) /\
  2^(k+1) - v = next_gap (2^k-a) b.
Proof.
  intros K A B X Y Run. apply append_step in Run. subst s.
  unfold appended. rewrite register_lookup_set.
  assert (L:uint (register_lookup R0 rs) < 2^63).
  { rewrite X. assert (2^k <= 2^63) by (apply Z.pow_le_mono_r;lia). lia. }
  set (w := or_vec (register_lookup R4 rs) (shiftl (register_lookup R0 rs) 1)).
  assert (E:uint w = Z.lor b (Z.shiftl a 1)).
  { rewrite word_unsigned. unfold w.
    change (bv_unsigned (bv_or (register_lookup R4 rs) (shiftl (register_lookup R0 rs) 1)) = Z.lor b (Z.shiftl a 1)).
    rewrite bv_or_unsigned, <- !word_unsigned, shift_prefix by assumption.
    now rewrite X,Y. }
  assert (Range:0 <= uint w < modulus).
  { rewrite word_unsigned. exact (bv_unsigned_in_range 64 w). }
  pose proof (gap_step k a b K A B) as G.
  rewrite <- E, Z.mod_small in G by assumption. exact G.
Qed.
Print Assumptions append_gap.
