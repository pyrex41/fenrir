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
Require Import ScanReply DecimalIssue DecimalFrame FrameBytes.

Lemma cursor_decrement rs :
  0 < uint (register_lookup R5 rs) ->
  uint (previous_byte rs) = uint (register_lookup R5 rs) - 1.
Proof.
  rewrite !word_unsigned. intro P.
  set (w := register_lookup R5 rs).
  change (bv_unsigned (bv_add w (Z_to_bv 64 18446744073709551615)) =
    bv_unsigned w - 1).
  rewrite bv_add_unsigned.
  change (bv_wrap 64 (bv_unsigned w + 18446744073709551615) = bv_unsigned w - 1).
  replace (bv_unsigned w + 18446744073709551615) with
    (bv_unsigned w - 1 + bv_modulus 64) by
    (change (bv_modulus 64) with 18446744073709551616; lia).
  rewrite bv_wrap_add_modulus_1. apply bv_wrap_small.
  pose proof (bv_unsigned_in_range 64 w) as Range.
  change (0 <= bv_unsigned w < 18446744073709551616) in Range.
  change (0 < bv_unsigned w) in P.
  change (0 <= bv_unsigned w - 1 < 18446744073709551616). lia.
Qed.

Lemma low_byte_exact rs :
  0 <= uint (register_lookup R1 rs) < 256 ->
  uint (low_byte rs) = uint (register_lookup R1 rs).
Proof.
  intro D. rewrite octet_unsigned.
  change (bv_unsigned (bv_extract 0 8 (register_lookup R1 rs)) =
    uint (register_lookup R1 rs)).
  rewrite bv_extract_unsigned, Z.shiftr_0_r, <- word_unsigned.
  apply bv_wrap_small. exact D.
Qed.

(* Byte-level postcondition of the pending Mem_set. The actual response
   still needs to be established by the architectural memory proof. *)
Theorem store_preserves_suffix rs initial ram endp bs :
  0 < uint (register_lookup R5 rs) ->
  0 <= uint (register_lookup R1 rs) < 256 ->
  suffix_frame initial ram endp (uint (register_lookup R5 rs)) bs ->
  suffix_frame initial
    (store 1 ram (uint (previous_byte rs)) (uint (low_byte rs)))
    endp (uint (previous_byte rs)) (uint (register_lookup R1 rs)::bs).
Proof.
  intros P D H. rewrite (cursor_decrement rs P), (low_byte_exact rs D).
  apply prepend_byte; assumption.
Qed.
Print Assumptions store_preserves_suffix.
