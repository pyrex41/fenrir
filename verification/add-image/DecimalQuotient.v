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
Require Import DecimalWords DecimalDivision SailStdpp.Real.

Definition quotient_bits (u:Z) : mword 64 :=
  autocast (T := mword) (integer_subrange (u / 10) 63 0).
Definition divided rs :=
  register_set R3 (quotient_bits (uint (register_lookup R2 rs)))
    (register_set SEE 782 (reset rs)).

Lemma quotient_safe pc rs :
  register_lookup R4 rs = Ox"000000000000000A" ->
  permitted (reset rs) (__DecodeA64 pc (decimal_word 27))
    (cons (Name SEE) (cons (Name R3) nil)).
Proof.
  intro Ten. rewrite quotient_word. unfold reset. permit.
Qed.

Lemma quotient_result pc rs s :
  register_lookup R4 rs = Ox"000000000000000A" ->
  sexec (reset rs) (__DecodeA64 pc (decimal_word 27)) s tt -> s = divided rs.
Proof.
  intro Ten. rewrite quotient_word. unfold reset. intro H.
  sx_bwd H. destruct H as [-> _].
  simplify_regs. rewrite ?subrange_full_64, ?zero_extend_64, ?Ten.
  assert (N : 0 <= uint (register_lookup R2 rs)).
  { rewrite word_unsigned. apply bv_unsigned_in_range. }
  change (register_set R3 (autocast (T := mword) (integer_subrange
    (RoundTowardsZero (div_real (to_real (uint (register_lookup R2 rs))) (to_real 10))) 63 0))
    (register_set SEE 782 (reset rs)) = divided rs).
  rewrite unsigned_round_div by lia. reflexivity.
Qed.

Theorem quotient_step pc rs s :
  register_lookup R4 rs = Ox"000000000000000A" ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 27)) s tt <-> s = divided rs).
Proof.
  intro Ten. split; [apply quotient_result; exact Ten|].
  destruct (permitted_progress _ _ _ _ (quotient_safe pc rs Ten)) as (t&[]&Exec).
  intro E. rewrite E, <- (quotient_result pc rs t Ten Exec). exact Exec.
Qed.
Print Assumptions quotient_step.
