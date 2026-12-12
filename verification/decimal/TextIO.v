(* Canonical representations are defined independently of the parser and
   printer. A nonzero magnitude has no leading zero, zero is exactly "0". *)
Require Import Link Strings DigitMap.
Open Scope Z_scope.

Definition spelling sign ds : text :=
  match ds with
  | [] => [48%N]
  | _ => if sign =? 1 then decimal (rev ds) else 45%N :: decimal (rev ds)
  end.
Lemma positive_stripped d ds : stripped (d::ds) -> 0 < magnitude (d::ds).
Proof.
  intros D. apply (shorter [] (d::ds)); [constructor|exact D|cbn;lia].
Qed.
Lemma digit_text d : 0 <= d <= 9 ->
    dec_text d = [ascii_digit d] /\ text_eqb [45%N] [ascii_digit d] = false.
Proof.
  intros D. assert (d=0 \/ d=1 \/ d=2 \/ d=3 \/ d=4 \/ d=5 \/ d=6 \/ d=7 \/ d=8 \/ d=9) as Cases by lia.
  repeat match goal with H : _ \/ _ |- _ => destruct H end; subst; split;reflexivity.
Qed.

Section IO.
Variable P : profile.
Hypothesis stack : stack_limit P = None.
Ltac val := apply literal;reflexivity.
Ltac enter_fn D B := eapply enter; [exact D|reflexivity|];unfold B.
Ltac field :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|field|first [apply pair_ok|apply hd_ok|apply tl_ok];apply core]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|field|field|
        first [apply nil_ok|apply not_nil_ok|apply eq_ok|apply cons_ok];apply core]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|field]]|eapply both;[exact stack|field|field]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both;[exact stack|field|field]
  | _ => val
  end.
Ltac pick := eapply select_case; [exact stack|field|].
Ltac reject := eapply skip_case; [exact stack|field|].
Ltac make_pair := eapply call2; [exact stack| | |apply cons_ok,core].

Lemma print_digits ds : digits ds ->
  invokes P linked digits_name [encoded ds] (VStr (decimal ds)).
Proof.
  induction ds as [|d ds IH]; intros D; enter_fn has_digits digits_body.
  - pick. val.
  - inversion D;subst. reject. pick.
    eapply call2; [exact stack| | |].
    + eapply call1; [exact stack|field|apply print_int].
    + eapply call1; [exact stack|field|apply IH;assumption].
    + rewrite (proj1 (digit_text d ltac:(lia))). apply concat_text.
Qed.
Ltac print_mag ds D :=
  eapply call1; [exact stack|eapply call1; [exact stack|field|apply reverse_digits;auto with definitions]|
    apply print_digits;apply Forall_rev;exact D].

Theorem show_correct sign ds : canonical sign ds ->
  invokes P linked show_name [signed sign ds] (VStr (spelling sign ds)).
Proof.
  intros [[D S] A]. enter_fn has_show show_body.
  destruct ds as [|d ds].
  - pick. val.
  - reject. destruct A as [-> | [-> G]].
    + pick. print_mag (d::ds) D.
    + reject. pick. eapply call2; [exact stack|val|print_mag (d::ds) D|apply concat_text].
Qed.

Lemma parse_unsigned d ds zs :
  digits (d::ds) ->
  invokes P linked mag_name [chars (decimal (d::ds))] (encoded zs) ->
  invokes P linked parse_chars_name [chars (decimal (d::ds))] (signed 1 zs).
Proof.
  intros D M. enter_fn has_parse_chars parse_chars_body.
  eapply skip_case; [exact stack| |].
  - eapply both; [exact stack|field|].
    eapply call2; [exact stack|val|field|].
    pose proof (string_eq P [45%N] [ascii_digit d]) as H.
    inversion D;subst. rewrite (proj2 (digit_text d ltac:(lia))) in H. exact H.
  - pick. make_pair; [val|]. make_pair; [eapply call1; [exact stack|val|exact M]|val].
Qed.

Lemma parse_minus d ds :
  invokes P linked mag_name [chars (decimal (rev (d::ds)))] (encoded (d::ds)) ->
  invokes P linked parse_chars_name [chars (spelling (-1) (d::ds))] (signed (-1) (d::ds)).
Proof.
  intros M. enter_fn has_parse_chars parse_chars_body.
  eapply select_case; [exact stack| |].
  - eapply both; [exact stack|field|]. eapply call2; [exact stack|val|field|apply string_eq].
  - eapply call1; [exact stack| |].
    + make_pair; [val|]. make_pair; [eapply call1; [exact stack|field|exact M]|val].
    + enter_fn has_norm norm_body. reject. pick. val.
Qed.

Lemma mag_zero :
  invokes P linked mag_name [chars (decimal [0])] (encoded []).
Proof.
  assert (digits [0]) as D by (repeat constructor;lia).
  destruct (strip_correct P linked stack core has_rev_aux has_reverse has_drop has_strip [0] D)
    as [[|x xs] [S [M R]]].
  - exact (mag_correct P stack [0] [] D R).
  - pose proof (positive_stripped x xs S). change (magnitude (x::xs) = 0) in M. lia.
Qed.

Theorem parse_correct sign ds : canonical sign ds ->
  invokes P linked parse_name [VStr (spelling sign ds)] (signed sign ds).
Proof.
  intros [S A]. enter_fn has_parse parse_body.
  eapply call1; [exact stack|eapply call1; [exact stack|val|apply explode_text;exact stack]|].
  destruct ds as [|d ds].
  - assert (sign=1) by (cbn [magnitude] in A;lia). subst.
    apply (parse_unsigned 0 [] []); [repeat constructor;lia|exact mag_zero].
  - pose proof (mag_correct P stack _ _ (proj1 S)
      (strip_identity P linked stack core has_rev_aux has_reverse has_drop has_strip _ S)) as M.
    destruct A as [-> | [-> G]].
    + change (invokes P linked parse_chars_name [chars (decimal (rev (d::ds)))] (signed 1 (d::ds))).
      pose proof (Forall_rev (proj1 S)) as D.
      remember (rev (d::ds)) as l eqn:E. destruct l as [|x xs].
      * apply (f_equal (@List.length Z)) in E. rewrite rev_length in E. discriminate.
      * now apply parse_unsigned.
    + now apply parse_minus.
Qed.
End IO.
Print Assumptions show_correct.
Print Assumptions parse_correct.
