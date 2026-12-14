(* The Sail UDIV definition uses real division and rounds towards zero.
   The formatter uses a nonnegative magnitude, including 2^63. *)
From Coq Require Import Reals ZArith Lia.
Require Import SailStdpp.Real armv9.
Open Scope Z_scope.

Lemma unsigned_round_div m n :
  0 <= m -> 0 < n ->
  RoundTowardsZero (div_real (to_real m) (to_real n)) = m / n.
Proof.
  intros M N. unfold RoundTowardsZero, lt_real, div_real, to_real.
  assert (P : (0 < IZR n)%R) by (apply IZR_lt; exact N).
  assert (D : IZR n <> 0%R) by (apply Rgt_not_eq; exact P).
  assert (B : (IZR (m/n) <= IZR m / IZR n)%R).
  { apply Rmult_le_reg_l with (r := IZR n); [exact P|].
    unfold Rdiv. rewrite <- Rmult_assoc, Rinv_r_simpl_m by exact D.
    rewrite <- mult_IZR. apply IZR_le. apply Z.mul_div_le. exact N. }
  assert (T : (IZR m / IZR n < IZR (m/n + 1))%R).
  { apply Rmult_lt_reg_l with (r := IZR n); [exact P|].
    unfold Rdiv. rewrite <- Rmult_assoc, Rinv_r_simpl_m by exact D.
    rewrite <- mult_IZR. apply IZR_lt.
    pose proof (Z.div_mod m n ltac:(lia)).
    pose proof (Z.mod_pos_bound m n N). rewrite Z.mul_add_distr_l. lia. }
  destruct (Rlt_dec (IZR m / IZR n) (IZR 0)) as [Neg|Nonneg].
  - exfalso. apply (Rlt_not_le _ _ Neg).
    eapply Rle_trans; [|exact B]. apply IZR_le. apply Z.div_pos; lia.
  - unfold round_down. rewrite <- (up_tech _ _ B T). lia.
Qed.
Print Assumptions unsigned_round_div.
