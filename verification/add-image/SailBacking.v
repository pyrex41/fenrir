(* A memory for the compiler proof is indexed by byte address. Relate a
   physical word transaction to a virtual view. No global identity map
   or permission for unrelated memory is assumed. *)
Require Import Link Image Application FrameBytes.
Open Scope Z_scope.

Definition view (mapping:Z -> Z) (ram:memory) : memory :=
  fun q => ram (mapping q).

Definition covers (mapping:Z -> Z) va pa :=
  0 <= pa /\ pa + 8 <= 2^56 /\ pa mod 8 = 0 /\
  (forall i, 0 <= i < 8 -> mapping (va+i) = pa+i) /\
  (forall q, q < va \/ va+8 <= q -> mapping q < pa \/ pa+8 <= mapping q).

Lemma view_word n mapping ram guest va pa v q :
  (forall i, 0 <= i < Z.of_nat n -> mapping (va+i) = pa+i) ->
  va <= q < va + Z.of_nat n ->
  store n ram pa v (mapping q) = store n guest va v q.
Proof.
  revert ram guest va pa v q. induction n;intros ram guest va pa v q M Q;[lia|].
  rewrite Nat2Z.inj_succ in Q,M.
  cbn [store]. destruct (Z.eq_dec q va) as [->|N].
  - pose proof (M 0 ltac:(lia)) as B. rewrite !Z.add_0_r in B.
    rewrite B, !unchanged by lia. unfold replace_byte. now rewrite !Z.eqb_refl.
  - apply IHn.
    + intros i I. replace (va+1+i) with (va+(1+i)) by lia. rewrite M by lia. lia.
    + lia.
Qed.

Theorem mapped_store mapping ram va pa v :
  covers mapping va pa -> forall q,
  view mapping (store 8 ram pa v) q = store 8 (view mapping ram) va v q.
Proof.
  intros (_&_&_&InWord&Outside) q.
  destruct (Z_lt_ge_dec q va); [unfold view;rewrite !unchanged by (try apply Outside;lia);reflexivity|].
  destruct (Z_lt_ge_dec q (va+8)).
  - unfold view. apply view_word;[exact InWord|change (Z.of_nat 8) with 8;lia].
  - unfold view. rewrite !unchanged by (try apply Outside;lia). reflexivity.
Qed.
Print Assumptions view_word.
Print Assumptions mapped_store.
