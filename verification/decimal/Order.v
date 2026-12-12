(* Ordering by length is valid only for stripped magnitudes. Ordering by
   most-significant digit requires two proper lists of the same length. *)
Require Import Machine Carry.
Open Scope Z_scope.

Fixpoint radix (n:nat) := match n with O => 1 | S k => 10 * radix k end.
Definition msvalue (xs:list Z) := magnitude (rev xs).
Definition stripped xs := digits xs /\
  match rev xs with [] => True | x::_ => 0 < x end.
Definition order (a b z:Z) :=
  (a < b /\ z = -1) \/ (a = b /\ z = 0) \/ (b < a /\ z = 1).

Lemma radix_pos n : 0 < radix n.
Proof. induction n; cbn [radix]; lia. Qed.
Lemma radix_mono n m : (n <= m)%nat -> radix n <= radix m.
Proof.
  induction 1; [lia|]. cbn [radix]. pose proof (radix_pos m). lia.
Qed.
Lemma digit_range xs : digits xs -> 0 <= magnitude xs < radix (List.length xs).
Proof. induction 1; cbn [magnitude List.length radix]; lia. Qed.
Lemma append_digit xs d :
  magnitude (xs ++ [d]) = magnitude xs + radix (List.length xs) * d.
Proof. induction xs; cbn [app magnitude radix List.length]; [ring|rewrite IHxs;ring]. Qed.
Lemma head_digit x xs :
  msvalue (x::xs) = msvalue xs + radix (List.length xs) * x.
Proof. unfold msvalue. cbn [rev]. now rewrite append_digit, rev_length. Qed.
Lemma ms_range xs : digits xs -> 0 <= msvalue xs < radix (List.length xs).
Proof.
  unfold msvalue, digits. intros D. apply Forall_rev in D.
  apply digit_range in D. now rewrite rev_length in D.
Qed.
Lemma head_lt x y xs ys : digits xs -> digits ys ->
  List.length xs = List.length ys -> x < y -> msvalue (x::xs) < msvalue (y::ys).
Proof.
  intros X Y E L. apply ms_range in X. apply ms_range in Y.
  rewrite !head_digit. rewrite E in *. nia.
Qed.
Lemma shorter xs ys : digits xs -> stripped ys ->
  (List.length xs < List.length ys)%nat -> magnitude xs < magnitude ys.
Proof.
  intros X [Y D] L. apply digit_range in X.
  rewrite <- (rev_length ys) in L.
  rewrite <- (rev_involutive ys) at 1.
  apply Forall_rev in Y. destruct (rev ys) as [|y tail]; [cbn in L; lia|].
  inversion Y; subst. change (magnitude xs < msvalue (y::tail)).
  rewrite head_digit. cbn [List.length] in L.
  pose proof (radix_mono (List.length xs) (List.length tail) ltac:(lia)).
  pose proof (ms_range tail ltac:(assumption)). nia.
Qed.
Lemma equal_heads x xs ys z : List.length xs = List.length ys ->
  order (msvalue xs) (msvalue ys) z -> order (msvalue (x::xs)) (msvalue (x::ys)) z.
Proof. unfold order. rewrite !head_digit. intros E. rewrite E. lia. Qed.
