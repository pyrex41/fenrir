(* Totality for the mixed-sign path's digit subtraction. The inputs must
   have sufficient value AND length. Magnitude alone allows high zeroes. *)
Require Import Machine Carry Terms.
Open Scope Z_scope.

Lemma lt_ok P s a b : installed s PLt -> invokes P s (t "<") [int a;int b] (VBool (Z.ltb a b)).
Proof.
  unfold installed. intros H k Phi h T. eapply term_tau; [|exact T].
  cbn [next ctl mem kont ret_move apply_value app]. unfold call_named.
  cbn [prim_name] in H. rewrite H. reflexivity.
Qed.

Section Borrow.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis def : user s borrow_name borrow_params borrow_body.
Hypothesis prim : forall p, installed s p.
Definition borrow xs ys c zs :=
  invokes P s borrow_name [encoded xs;encoded ys;int c] (encoded zs).

Ltac scalar :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|scalar|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|scalar|scalar|
        first [apply nil_ok|apply not_nil_ok|apply eq_ok|apply cons_ok|
               apply plus_ok|apply minus_ok|apply lt_ok]; apply prim]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|scalar]] | eapply both; [exact stack|scalar|scalar]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both; [exact stack|scalar|scalar]
  | |- runs _ _ _ _ _ => apply literal; reflexivity
  end.
Ltac start_borrow :=
  unfold borrow; eapply enter; [exact def|reflexivity|]; unfold borrow_body.
Ltac use_arm := eapply select_case; [exact stack|scalar|].
Ltac pass_arm := eapply skip_case; [exact stack|scalar|].
Ltac descend H := eapply call3; [exact stack|scalar|scalar|scalar|exact H].
Ltac show_digit G H :=
  start_borrow; pass_arm; pass_arm; use_arm;
  eapply binding; [exact stack|scalar|]; eapply branch; [exact stack|scalar|];
  rewrite G; cbn iota;
  eapply call2; [exact stack|scalar|descend H|apply cons_ok; apply prim].

Lemma borrow_empty c : borrow [] [] c [].
Proof. start_borrow. use_arm. scalar. Qed.
Lemma borrow_pad x xs c zs :
  borrow (x::xs) [0] c zs -> borrow (x::xs) [] c zs.
Proof. intros H. start_borrow. pass_arm. use_arm. descend H. Qed.
Lemma borrow_negative x xs y ys c zs : x-(y+c) < 0 ->
  borrow xs ys 1 zs -> borrow (x::xs) (y::ys) c ((x-(y+c)+10)::zs).
Proof. intros G H. apply Z.ltb_lt in G. show_digit G H. Qed.
Lemma borrow_positive x xs y ys c zs : 0 <= x-(y+c) ->
  borrow xs ys 0 zs -> borrow (x::xs) (y::ys) c ((x-(y+c))::zs).
Proof. intros G H. apply Z.ltb_ge in G. show_digit G H. Qed.

Theorem borrow_correct xs ys c :
  digits xs -> digits ys -> 0 <= c <= 1 ->
  (List.length ys <= List.length xs)%nat -> magnitude ys + c <= magnitude xs ->
  exists zs, digits zs /\ magnitude zs = magnitude xs - magnitude ys - c /\
             List.length zs = List.length xs /\ borrow xs ys c zs.
Proof.
  remember (rank xs ys) as n eqn:E.
  revert xs ys c E. induction n using lt_wf_ind.
  intros [|x xs] [|y ys] c E X Y C L A; subst n; cbn [List.length] in L; cbn [magnitude] in A.
  - exists []. split; [constructor|]. split; [cbn [magnitude]; lia|].
    split; [reflexivity|apply borrow_empty].
  - lia.
  - destruct (H _ (right_pad x xs) _ _ c eq_refl X ltac:(repeat constructor; lia)
        C ltac:(cbn [List.length]; lia) A) as [zs [D [M [B R]]]].
    exists zs. split; [exact D|]. split; [exact M|]. split; [exact B|now apply borrow_pad].
  - inversion X; inversion Y; subst.
    specialize (H _ (advance x y xs ys) xs ys).
    destruct (Z_lt_ge_dec (x-(y+c)) 0).
    + destruct (H 1 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia) ltac:(lia) ltac:(lia))
        as [zs [D [M [B R]]]].
      exists ((x-(y+c)+10)::zs). split; [constructor; [lia|exact D]|].
      split; [cbn [magnitude]; lia|]. split; [cbn [List.length]; congruence|now apply borrow_negative].
    + destruct (H 0 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia) ltac:(lia) ltac:(lia))
        as [zs [D [M [B R]]]].
      exists ((x-(y+c))::zs). split; [constructor; [lia|exact D]|].
      split; [cbn [magnitude]; lia|]. split; [cbn [List.length]; congruence|apply borrow_positive; [lia|exact R]].
Qed.
End Borrow.
Print Assumptions borrow_correct.
