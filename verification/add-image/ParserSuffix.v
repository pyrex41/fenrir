(* The unread suffix must still complete the same mathematical operand. *)
Require Import Link CheckedAdd AddFlag Call Request.
Open Scope Z_scope.

Definition completes src i n a result rest :=
  consume n a (List.skipn i src) = Some (result,rest).

Lemma completes_next src i n a result rest :
  completes src i (S n) a result rest ->
  completes src (S i) n (2*a+(List.nth i src 0-48)) result rest.
Proof.
  unfold completes. revert src.
  induction i as [|i IH];intros [|d ds] H;try discriminate.
  - cbn [List.skipn consume] in H. cbn [List.skipn List.nth].
    destruct (((d-48 =? 0) || (d-48 =? 1)) && (2*a+(d-48) <? modulus))%bool;
      [exact H|discriminate].
  - exact (IH ds H).
Qed.
Print Assumptions completes_next.

Lemma completes_first x y :
  completes (request x y) 0 64 0 (x mod modulus) (bits y ++ [0])%list.
Proof.
  unfold completes,request,bits. rewrite List.skipn_O.
  apply consume_encode;[lia|]. apply Z.mod_pos_bound. unfold modulus. lia.
Qed.
Print Assumptions completes_first.

Lemma completes_second x y :
  completes (request x y) 64 64 0 (y mod modulus) [0]%list.
Proof.
  unfold completes,request,bits. rewrite List.skipn_app,encode_length,Nat.sub_diag,List.skipn_O.
  rewrite List.skipn_all2 by (rewrite encode_length;lia).
  rewrite List.app_nil_l. apply consume_encode;[lia|].
  apply Z.mod_pos_bound. unfold modulus. lia.
Qed.
Print Assumptions completes_second.

Lemma completes_done src i a result rest :
  completes src i 0 a result rest -> a = result /\ List.skipn i src = rest.
Proof. unfold completes. cbn [consume]. intro H. inversion H. auto. Qed.
Print Assumptions completes_done.
