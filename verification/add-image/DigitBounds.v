(* The request contract separates both bit ranges from the final zero. *)
Require Import Link CheckedAdd AddFlag Call Request.
Open Scope Z_scope.
Lemma encoded_digit n u i :
  (i < n)%nat ->
  let b := List.nth i (encode n u) 0 in b = 48 \/ b = 49.
Proof.
  revert u i. induction n;intros u i L;[lia|].
  cbn [encode]. destruct (Nat.lt_ge_cases i n) as [Before|Last].
  - rewrite List.app_nth1 by (rewrite encode_length;assumption).
    apply IHn. exact Before.
  - rewrite List.app_nth2 by (rewrite encode_length;assumption).
    rewrite encode_length. replace (i-n)%nat with O by lia.
    cbn [List.nth]. pose proof (Z.mod_pos_bound u 2 ltac:(lia)). lia.
Qed.

Theorem request_digit x y i :
  (i < 128)%nat ->
  let b := List.nth i (request x y) 0 in b = 48 \/ b = 49.
Proof.
  intro L. unfold request,bits. destruct (Nat.lt_ge_cases i 64) as [A|B].
  - rewrite List.app_nth1 by (rewrite encode_length;assumption).
    apply encoded_digit. exact A.
  - rewrite List.app_nth2 by (rewrite encode_length;assumption).
    rewrite encode_length. rewrite List.app_nth1 by (rewrite encode_length;lia).
    apply encoded_digit. lia.
Qed.
Theorem request_end x y : List.nth 128 (request x y) 1 = 0.
Proof.
  unfold request,bits.
  do 2 rewrite List.app_nth2 by (rewrite encode_length;try rewrite encode_length;lia).
  rewrite !encode_length. reflexivity.
Qed.
Print Assumptions encoded_digit.
Print Assumptions request_digit.
Print Assumptions request_end.
