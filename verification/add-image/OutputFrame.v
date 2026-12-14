Require Import Link CheckedAdd AddFlag Call Request FrameBytes OutputDigit.
Open Scope Z_scope.

Definition written_suffix (initial ram:memory) base width u done :=
  (forall j, (j < done)%nat ->
    ram (base + Z.of_nat (width - S j)) = output_digit u j) /\
  (forall p, p < base + Z.of_nat (width-done) \/ base + Z.of_nat width <= p ->
    ram p = initial p).

Lemma suffix_empty initial base width u :
  written_suffix initial initial base width u 0.
Proof. split; intros;[lia|reflexivity]. Qed.
Print Assumptions suffix_empty.

Theorem suffix_store initial ram base width u done :
  (done < width)%nat -> written_suffix initial ram base width u done ->
  let q := u / 2^Z.of_nat done in
  let p := base + Z.of_nat (width-S done) in
  written_suffix initial (replace_byte ram p (48+Z.land q 1)) base width u (S done).
Proof.
  intros L (Digits&Frame) q p. unfold replace_byte. split.
  - intros j J. destruct (Z.eqb_spec (base + Z.of_nat (width-S j)) p).
    + assert (j = done) by (unfold p in *;lia). subst j.
      exact (proj1 (output_extraction u done)).
    + apply Digits. unfold p in *. lia.
  - intros a H. destruct (Z.eqb_spec a p);[unfold p in *;lia|].
    apply Frame. lia.
Qed.
Print Assumptions suffix_store.

Theorem suffix_complete initial ram base z :
  written_suffix initial ram base 64 (z mod modulus) 64 ->
  (forall i, (i < 64)%nat -> ram (base + Z.of_nat i) = List.nth i (bits z) 0) /\
  (forall p, p < base \/ base+64 <= p -> ram p = initial p).
Proof.
  intros (Digits&Frame). split.
  - intros i L. specialize (Digits (63-i)%nat ltac:(lia)).
    rewrite <- (encode_position 64 (z mod modulus) (63-i)%nat ltac:(lia)) in Digits.
    replace (64-S (63-i))%nat with i in Digits by lia. exact Digits.
  - intros p H. apply Frame. lia.
Qed.
Print Assumptions suffix_complete.
