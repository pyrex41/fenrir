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

Require Import ScanReply OutputDigit OutputFrame FrameBytes SailReporter.
Definition output_octet (w:mword 64) : mword 8 :=
  autocast (T:=mword) (subrange_vec_dec w (8-1) 0).

Lemma output_octet_exact w u j :
  uint w = output_digit u j -> uint (output_octet w) = output_digit u j.
Proof.
  intro D. rewrite octet_unsigned.
  change (bv_unsigned (bv_extract 0 8 w) = output_digit u j).
  rewrite bv_extract_unsigned, Z.shiftr_0_r, <- word_unsigned,D.
  apply bv_wrap_small. change (0 <= output_digit u j < 256).
  unfold output_digit. pose proof (Z.mod_pos_bound (u / 2^Z.of_nat j) 2 ltac:(lia)). lia.
Qed.
Print Assumptions output_octet_exact.

Lemma output_address (base index:mword 64) :
  uint base + uint index < 2^64 ->
  uint (add_vec base index) = uint base + uint index.
Proof.
  rewrite !word_unsigned. intro L.
  change (bv_unsigned (bv_add base index) = bv_unsigned base + bv_unsigned index).
  rewrite bv_add_unsigned. apply bv_wrap_small. split;[|exact L].
  apply Z.add_nonneg_nonneg;apply (bv_unsigned_in_range 64).
Qed.
Print Assumptions output_address.

Theorem output_update initial ram rs u j :
  (j < 64)%nat -> uint (sp rs) + 64 <= 2^64 ->
  uint (register_lookup R2 rs) = Z.of_nat (64-S j) ->
  uint (register_lookup R3 rs) = output_digit u j ->
  written_suffix initial ram (uint (sp rs)) 64 u j ->
  written_suffix initial (replace_byte ram
    (uint (add_vec (sp rs) (register_lookup R2 rs)))
    (uint (output_octet (register_lookup R3 rs)))) (uint (sp rs)) 64 u (S j).
Proof.
  intros L B N D Frame.
  rewrite output_address by lia. rewrite N,(output_octet_exact _ _ _ D).
  rewrite <- (proj1 (output_extraction u j)).
  exact (suffix_store initial ram _ 64 u j L Frame).
Qed.
Print Assumptions output_update.
