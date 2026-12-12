(* Normalization drops high zeroes and fixes both the numerical value and
   the length precondition needed to propagate a borrow. *)
Require Import Machine CarryTerm Carry Terms Borrow CompareTerms Lists Order SumTerms.
Open Scope Z_scope.

Lemma empty_pair P s : installed s PConsP ->
  invokes P s (t "cons?") [VNil] (VBool false).
Proof.
  unfold installed. intros H k Phi h T. eapply term_tau; [|exact T].
  cbn [next ctl mem kont ret_move apply_value app]. unfold call_named.
  cbn [prim_name] in H. rewrite H. reflexivity.
Qed.

Section Magnitudes.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis prim : forall p, installed s p.
Hypothesis rev_aux_def : user s rev_aux_name rev_aux_params rev_aux_body.
Hypothesis reverse_def : user s reverse_name reverse_params reverse_body.
Hypothesis drop_def : user s drop_name drop_params drop_body.
Hypothesis strip_def : user s strip_name strip_params strip_body.
Hypothesis carry_def : user s carry_name carry_params carry_body.
Hypothesis borrow_def : user s borrow_name borrow_params borrow_body.
Hypothesis plus_def : user s plus_mag_name plus_mag_params plus_mag_body.
Hypothesis minus_def : user s minus_mag_name minus_mag_params minus_mag_body.

Ltac val := apply literal;reflexivity.
Ltac begin_drop := eapply enter; [exact drop_def|reflexivity|]; unfold drop_body.
Ltac is_pair := eapply call1; [exact stack|val|apply pair_ok,prim].
Ltac zero_test :=
  eapply call2; [exact stack|val|eapply call1; [exact stack|val|apply hd_ok,prim]|].
Ltac last_arm := eapply select_case; [exact stack|val|val].

Lemma drop_identity xs : stripped xs ->
  invokes P s drop_name [encoded (rev xs)] (encoded (rev xs)).
Proof.
  intros [D Top]. destruct (rev xs) as [|x xs'].
  - begin_drop. eapply skip_case; [exact stack| |last_arm].
    eapply short; [exact stack|]. eapply call1; [exact stack|val|apply empty_pair,prim].
  - begin_drop. eapply skip_case; [exact stack| |last_arm].
    eapply both; [exact stack|is_pair|]. zero_test.
    assert ((0 =? x) = false) as E by (apply Z.eqb_neq;lia).
    pose proof (eq_ok P s 0 x (prim PEqual)) as F. rewrite E in F. exact F.
Qed.

Lemma drop_correct xs : digits xs ->
  exists zs, stripped zs /\ magnitude zs = msvalue xs /\
             invokes P s drop_name [encoded xs] (encoded (rev zs)).
Proof.
  induction xs as [|x xs IH]; intros D.
  - exists []. split; [split;[constructor|exact I]|]. split; [reflexivity|].
    apply (drop_identity []);split;[constructor|exact I].
  - destruct (Z.eq_dec x 0) as [-> | Ne].
    + inversion D; subst. destruct (IH ltac:(assumption)) as [zs [Zs [M R]]].
      exists zs. split; [exact Zs|]. split; [rewrite head_digit;lia|].
      begin_drop. eapply select_case; [exact stack| |].
      * eapply both; [exact stack|is_pair|]. zero_test. apply eq_ok,prim.
      * eapply call1; [exact stack|eapply call1; [exact stack|val|apply tl_ok,prim]|exact R].
    + assert (stripped (rev (x::xs))) as S.
      { split; [apply Forall_rev;exact D|]. rewrite rev_involutive. inversion D; lia. }
      exists (rev (x::xs)). split; [exact S|]. split; [reflexivity|].
      pose proof (drop_identity _ S) as H. rewrite rev_involutive in *. exact H.
Qed.

Lemma do_strip xs zs :
  invokes P s drop_name [encoded (rev xs)] (encoded (rev zs)) ->
  invokes P s strip_name [encoded xs] (encoded zs).
Proof.
  intros R. eapply enter; [exact strip_def|reflexivity|]. unfold strip_body.
  eapply call1; [exact stack| |].
  - eapply call1; [exact stack|eapply call1; [exact stack|val|apply reverse_digits;assumption]|exact R].
  - pose proof (reverse_digits P s stack prim rev_aux_def reverse_def (rev zs)) as F.
    now rewrite rev_involutive in F.
Qed.

Lemma strip_identity xs : stripped xs -> invokes P s strip_name [encoded xs] (encoded xs).
Proof. intros D. apply do_strip, drop_identity, D. Qed.

Theorem strip_correct xs : digits xs ->
  exists zs, stripped zs /\ magnitude zs = magnitude xs /\
             invokes P s strip_name [encoded xs] (encoded zs).
Proof.
  intros D. destruct (drop_correct (rev xs) (Forall_rev D)) as [zs [Zs [M R]]].
  unfold msvalue in M. rewrite rev_involutive in M.
  exists zs. split; [exact Zs|]. split; [exact M|now apply do_strip].
Qed.

Ltac magnitudes def body R F :=
  eapply enter; [exact def|reflexivity|]; unfold body;
  eapply call1; [exact stack|eapply call3; [exact stack|val|val|val|exact R]|exact F].

Theorem plus_correct xs ys : digits xs -> digits ys ->
  exists zs, stripped zs /\ magnitude zs = magnitude xs + magnitude ys /\
    invokes P s plus_mag_name [encoded xs;encoded ys] (encoded zs).
Proof.
  intros X Y.
  destruct (carry_correct P s stack carry_def prim xs ys 0 X Y ltac:(lia)) as [ds [D [M R]]].
  destruct (strip_correct ds D) as [zs [Zs [E F]]].
  exists zs. split; [exact Zs|]. split; [lia|]. magnitudes plus_def plus_mag_body R F.
Qed.

Theorem minus_correct xs ys : stripped xs -> stripped ys -> magnitude ys <= magnitude xs ->
  exists zs, stripped zs /\ magnitude zs = magnitude xs - magnitude ys /\
    invokes P s minus_mag_name [encoded xs;encoded ys] (encoded zs).
Proof.
  intros X Y L. assert (List.length ys <= List.length xs)%nat as Len.
  { destruct (le_lt_dec (List.length ys) (List.length xs)); [assumption|].
    pose proof (shorter xs ys (proj1 X) Y ltac:(lia));lia. }
  destruct (borrow_correct P s stack borrow_def prim xs ys 0 (proj1 X) (proj1 Y)
    ltac:(lia) Len ltac:(lia)) as [ds [D [M [_ R]]]].
  destruct (strip_correct ds D) as [zs [Zs [E F]]].
  exists zs. split; [exact Zs|]. split; [lia|]. magnitudes minus_def minus_mag_body R F.
Qed.
End Magnitudes.
Print Assumptions plus_correct.
Print Assumptions minus_correct.
