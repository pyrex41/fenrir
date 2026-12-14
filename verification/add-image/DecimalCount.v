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
Require Import DecimalWords DecimalFetch DecimalLength DecimalCursor DecimalPair
  DecimalRemainder CallerRead.

Definition length_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R1) nil))) (decimal_word 37).
Definition length_next rs := pc_next (decimal_length (clear_branch rs)).

Lemma length_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A8C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (length_instr rs last <-> last = length_next rs).
Proof.
  intros P E. unfold length_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_length (clear_branch rs))).
  - unfold pc_after,length_next,decimal_length,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_length_safe.
  - intros pc s. apply decimal_length_step.
  - unfold decimal_length,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma limit_value (s:mword 64) : uint s = uint caller_slot - 32 ->
  decimal_cursor_base s = caller_slot.
Proof.
  intro H.
  assert (S : s = Z_to_bv 64 (uint caller_slot - 32)).
  { apply bv_eq. rewrite <- word_unsigned,H. vm_compute. reflexivity. }
  rewrite S. vm_compute. reflexivity.
Qed.

Lemma count_value x y n :
  0 <= n <= 20 -> uint y + n = uint x ->
  uint (decimal_length_base x y) = n.
Proof.
  intros Bound Cursor.
  change (uint (low_word (uint x + uint (not_vec y) + 1)) = n).
  rewrite slice64, !word_unsigned.
  change (bv_wrap 64 (bv_unsigned x + bv_unsigned (bv_not y) + 1) = n).
  rewrite bv_not_unsigned.
  change (bv_wrap 64 (bv_unsigned x + bv_wrap 64 (Z.lnot (bv_unsigned y)) + 1) = n).
  replace (bv_unsigned x + bv_wrap 64 (Z.lnot (bv_unsigned y)) + 1)
    with (bv_unsigned x + 1 + bv_wrap 64 (Z.lnot (bv_unsigned y))) by lia.
  rewrite bv_wrap_add_idemp_r.
  rewrite <- Z.opp_lnot. rewrite !word_unsigned in Cursor.
  rewrite bv_wrap_small; [lia|].
  change (bv_modulus 64) with 18446744073709551616. lia.
Qed.
Print Assumptions length_loaded.
Print Assumptions count_value.
