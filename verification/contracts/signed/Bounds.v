(* Discharge exact I64 bound literals on the machine. Isolate the remaining
   comparison and printing premises at their actual KLambda call sites. *)
Require Import Machine Carry Terms.
Open Scope Z_scope.

Definition max_digits : list Z := [7;0;8;5;7;7;4;5;8;6;3;0;2;7;3;3;2;2;9].
Definition min_digits : list Z := [8;0;8;5;7;7;4;5;8;6;3;0;2;7;3;3;2;2;9].
Example max_value : magnitude max_digits = 9223372036854775807.
Proof. reflexivity. Qed.
Example min_value : magnitude min_digits = 9223372036854775808.
Proof. reflexivity. Qed.

Definition signed sign ds := VCons (int sign) (VCons (encoded ds) VNil).
Definition success str := VCons (VSym (t "ok")) (VCons (VStr str) VNil).
Definition overflow := VCons (VSym (t "trap")) (VCons (VSym (t "overflow")) VNil).

Section Bounds.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis prim : forall p, installed s p.

Lemma no_args rho f v :
  invokes P s f [] v -> runs P s rho (ECall f []) v.
Proof. intros H k Phi h T. eapply term_next; [|apply H;exact T]. reflexivity. Qed.
Lemma le_ok a b : invokes P s (t "<=") [int a;int b] (VBool (Z.leb a b)).
Proof.
  pose proof (prim PLe) as H. unfold installed in H.
  intros k Phi h T. eapply term_tau; [|exact T].
  cbn [next ctl mem kont ret_move apply_value app]. unfold call_named.
  cbn [prim_name] in H. rewrite H. reflexivity.
Qed.

Ltac val := apply literal; reflexivity.
Ltac pair := eapply call2; [exact stack|val| |apply cons_ok; apply prim].
Ltac bound_digits :=
  lazymatch goal with
  | |- runs _ _ _ ENil _ => val
  | |- runs _ _ _ (ECall _ [_;_]) _ => pair; bound_digits
  end.

Hypothesis upper_def : user s upper_name upper_params upper_body.
Hypothesis lower_def : user s lower_name lower_params lower_body.
Lemma upper_exact : invokes P s upper_name [] (encoded max_digits).
Proof. eapply enter; [exact upper_def|reflexivity|]. unfold upper_body. bound_digits. Qed.
Lemma lower_exact : invokes P s lower_name [] (encoded min_digits).
Proof. eapply enter; [exact lower_def|reflexivity|]. unfold lower_body. bound_digits. Qed.

Hypothesis fits_def : user s fits_name fits_params fits_body.
Definition compares xs ys :=
  exists n, invokes P s (t "tc0.i64.cmp") [encoded xs;encoded ys] (int n) /\
            (n <=? 0) = (magnitude xs <=? magnitude ys).

Ltac test_sign :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|test_sign|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|test_sign|test_sign|first [apply nil_ok|apply eq_ok]; apply prim]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|test_sign]]|eapply both; [exact stack|test_sign|test_sign]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both; [exact stack|test_sign|test_sign]
  | _ => val
  end.
Ltac test_bound bound cmp :=
  eapply select_case; [exact stack|test_sign|];
  eapply call2; [exact stack| |val|apply le_ok];
  eapply call2; [exact stack|test_sign|apply no_args; exact bound|exact cmp].

Lemma fits_positive ds : compares ds max_digits ->
  invokes P s fits_name [signed 1 ds] (VBool (magnitude ds <=? 9223372036854775807)).
Proof.
  intros [n [Cmp E]]. rewrite <- max_value, <- E.
  eapply enter; [exact fits_def|reflexivity|]. unfold fits_body. test_bound upper_exact Cmp.
Qed.
Lemma fits_negative ds : compares ds min_digits ->
  invokes P s fits_name [signed (-1) ds] (VBool (magnitude ds <=? 9223372036854775808)).
Proof.
  intros [n [Cmp E]]. rewrite <- min_value, <- E.
  eapply enter; [exact fits_def|reflexivity|]. unfold fits_body.
  eapply skip_case; [exact stack|test_sign|]. test_bound lower_exact Cmp.
Qed.

Hypothesis checked_def : user s checked_name checked_params checked_body.
Theorem checked_branch v (ok:bool) str :
  invokes P s fits_name [v] (VBool ok) ->
  (ok = true -> invokes P s (t "tc0.i64.show") [v] (VStr str)) ->
  invokes P s checked_name [v] (if ok then success str else overflow).
Proof.
  intros Fits Print. eapply enter; [exact checked_def|reflexivity|]. unfold checked_body.
  eapply branch; [exact stack|eapply call1; [exact stack|val|exact Fits]|].
  destruct ok; cbn iota.
  - pair. eapply call2; [exact stack| |val|apply cons_ok; apply prim].
    eapply call1; [exact stack|val|now apply Print].
  - pair. pair. val.
Qed.
End Bounds.
Print Assumptions fits_positive.
Print Assumptions fits_negative.
Print Assumptions checked_branch.
