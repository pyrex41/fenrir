From stdpp.bitvector Require Import definitions tactics.
Require Import SailStdpp.Real.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds.
Require Import SailReadOnly SailPrefix SailRegime SailArithmetic DecimalDivision.
Import Defs.
Open Scope Z.

Definition quotient_write (u:Z) :=
  X_set 3 64 (autocast (T := mword) (integer_subrange (u / 10) 63 0)).

Lemma divide_ten rs :
  register_lookup R4 rs = Ox"000000000000000A" ->
  reaches rs (quotient_write (uint (register_lookup R2 rs)))
    (execute_aarch64_instrs_integer_arithmetic_div 3 64 4 2 true).
Proof.
  intro Ten.
  assert (A : reads rs (fun v => v = register_lookup R2 rs) (X_read 2 64)).
  { apply Lookup. apply Returns. apply subrange_full_64. }
  assert (B : reads rs (fun v => v = register_lookup R4 rs) (X_read 4 64)).
  { apply Lookup. apply Returns. apply subrange_full_64. }
  unfold execute_aarch64_instrs_integer_arithmetic_div.
  eapply reaches_bind; [exact A|]. intros a ->.
  eapply reaches_bind; [exact B|]. intros b ->. rewrite Ten.
  eapply reaches_bind; [apply any_int|]. intros ignored _.
  set (u := uint (register_lookup R2 rs)).
  assert (N : 0 <= u).
  { unfold u. rewrite word_unsigned. apply bv_unsigned_in_range. }
  change (reaches rs (quotient_write u)
    (X_set 3 64 (autocast (T := mword) (integer_subrange
      (RoundTowardsZero (div_real (to_real u) (to_real 10))) 63 0)))).
  rewrite unsigned_round_div by lia. apply Here.
Qed.
Print Assumptions divide_ten.
