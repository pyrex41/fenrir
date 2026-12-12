(* A digit string is a sequence of ASCII code points. The captured map
   helper applies the actual lexical closure from tc0.i64.mag. *)
Require Import Link Strings.
Open Scope Z_scope.
Definition ascii_digit d := Z.to_N (48+d).
Definition decimal xs := map ascii_digit xs.
Definition mapper rho :=
  VLam (t "Z1286") (ECall digit_name [EVar (t "Z1286")]) rho.

Section Mapping.
Variable P : profile.
Hypothesis stack : stack_limit P = None.

Lemma decode_digit d : 0 <= d <= 9 ->
  invokes P linked digit_name [VStr [ascii_digit d]] (int d).
Proof.
  intros D. eapply enter; [exact has_digit|reflexivity|]. unfold digit_body.
  eapply call2; [exact stack| |apply literal;reflexivity|].
  - eapply call1; [exact stack|apply literal;reflexivity|apply codepoint].
  - pose proof (minus_ok P linked (Z.of_N (ascii_digit d)) 48 (core PSub)) as H.
    replace (Z.of_N (ascii_digit d)-48) with d in H by
      (unfold ascii_digit;rewrite Z2N.id by lia;lia). exact H.
Qed.

Lemma map_apply rho f arg saved d : 0 <= d <= 9 ->
  runs P linked rho f (mapper saved) ->
  runs P linked rho arg (VStr [ascii_digit d]) ->
  runs P linked rho (EApp f [arg]) (int d).
Proof.
  intros D F A k Phi h T.
  eapply term_tau; [cbn [next ctl mem kont eval_move];unfold push;rewrite stack;reflexivity|].
  apply F. eapply term_tau; [reflexivity|]. apply A. eapply term_tau; [reflexivity|].
  eapply (call1 P linked stack); [apply literal;reflexivity|apply decode_digit;exact D|exact T].
Qed.

Ltac val := apply literal;reflexivity.
Ltac unary := eapply call1; [exact stack|val|].
Ltac rev_digits := apply reverse_digits; auto with definitions.
Lemma map_acc saved xs acc : digits xs ->
  invokes P linked map_aux_name [mapper saved;chars (decimal xs);encoded acc]
          (encoded (rev acc ++ xs)).
Proof.
  revert acc. induction xs as [|x xs IH]; intros acc D;
    eapply enter; [exact has_map_aux|reflexivity| |exact has_map_aux|reflexivity|];
    unfold map_aux_body.
  - rewrite app_nil_r. eapply select_case; [exact stack| |unary;rev_digits].
    eapply call2; [exact stack|val|val|apply nil_ok,core].
  - inversion D;subst.
    eapply skip_case; [exact stack| |].
    + eapply call2; [exact stack|val|val|apply not_nil_ok,core].
    + eapply select_case; [exact stack|unary;apply pair_ok,core|].
      pose proof (IH (x::acc) ltac:(assumption)) as R.
      cbn [rev] in R. rewrite <- app_assoc in R.
      eapply call3; [exact stack|val|unary;apply tl_ok,core| |exact R].
      eapply call2; [exact stack| |val|apply cons_ok,core].
      eapply map_apply; [assumption|val|unary;apply hd_ok,core].
Qed.

Lemma map_digits saved xs : digits xs ->
  invokes P linked map_list_name [mapper saved;chars (decimal xs)] (encoded xs).
Proof.
  intros D. eapply enter; [exact has_map_list|reflexivity|]. unfold map_list_body.
  eapply call3; [exact stack|val|val|val|exact (map_acc saved xs [] D)].
Qed.

Theorem mag_correct xs ys : digits xs ->
  invokes P linked strip_name [encoded xs] (encoded ys) ->
  invokes P linked mag_name [chars (decimal (rev xs))] (encoded ys).
Proof.
  intros D R. eapply enter; [exact has_mag|reflexivity|]. unfold mag_body.
  eapply call1; [exact stack| |exact R]. eapply call1; [exact stack| |].
  - eapply call2; [exact stack|val|val|apply map_digits;apply Forall_rev;exact D].
  - pose proof (reverse_digits P linked stack core has_rev_aux has_reverse (rev xs)) as H.
    now rewrite rev_involutive in H.
Qed.
End Mapping.
Print Assumptions mag_correct.
