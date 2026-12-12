(* The string branch of the pinned kernel printer and explode, using
   Búri's exact text operations. No host printer hypothesis. *)
Require Import Link.
Open Scope Z_scope.
Definition chars (xs : text) := values (map (fun c => VStr [c]) xs).
Definition mode_a := VSym (t "shen.a").

Section Strings.
Variable P : profile.
Hypothesis stack : stack_limit P = None.
Ltac builtin p :=
  pose proof (core p) as H; unfold installed in H; cbn [prim_name] in H;
  intros k Phi h T; eapply term_tau; [|exact T];
  cbn [next ctl mem kont ret_move apply_value app]; unfold call_named;
  rewrite H; reflexivity.

Lemma concat_text a b : invokes P linked (t "cn") [VStr a;VStr b] (VStr (a++b)).
Proof. builtin PCn. Qed.
Lemma print_int n : invokes P linked (t "str") [int n] (VStr (dec_text n)).
Proof. builtin PStr. Qed.
Lemma codepoint c : invokes P linked (t "string->n") [VStr [c]] (int (Z.of_N c)).
Proof. builtin PStringToN. Qed.
Lemma string_eq a b :
  invokes P linked (t "=") [VStr a;VStr b] (VBool (text_eqb a b)).
Proof. builtin PEqual. Qed.
Lemma string_symbol a b :
  invokes P linked (t "=") [VStr a;VSym b] (VBool false).
Proof. builtin PEqual. Qed.
Lemma symbol_eq a b :
  invokes P linked (t "=") [VSym a;VSym b] (VBool (text_eqb a b)).
Proof. builtin PEqual. Qed.
Lemma string_nil a : invokes P linked (t "=") [VNil;VStr a] (VBool false).
Proof. builtin PEqual. Qed.
Lemma string_yes a : invokes P linked (t "string?") [VStr a] (VBool true).
Proof. builtin PStringP. Qed.
Lemma string_pair a : invokes P linked (t "cons?") [VStr a] (VBool false).
Proof. builtin PConsP. Qed.
Lemma first_text c cs : invokes P linked (t "pos") [VStr (c::cs);int 0] (VStr [c]).
Proof. builtin PPos. Qed.
Lemma rest_text c cs : invokes P linked (t "tlstr") [VStr (c::cs)] (VStr cs).
Proof. builtin PTlstr. Qed.

Lemma or_false rho a b :
  runs P linked rho a (VBool false) -> runs P linked rho b (VBool false) ->
  runs P linked rho (EOr a b) (VBool false).
Proof.
  intros A B k Phi h T.
  eapply term_tau; [cbn [next ctl mem kont eval_move]; unfold push; rewrite stack; reflexivity|].
  apply A.
  eapply term_tau; [cbn [next ctl mem kont ret_move]; unfold push; rewrite stack; reflexivity|].
  apply B. eapply term_tau; [reflexivity|exact T].
Qed.

Ltac enter_body D B := eapply enter; [exact D|reflexivity|]; unfold B.
Ltac literal_step := apply literal; reflexivity.
Ltac one := eapply call1; [exact stack|literal_step|].
Ltac two := eapply call2; [exact stack|literal_step|literal_step|].
Ltac pick := eapply select_case; [exact stack| |].
Ltac reject := eapply skip_case; [exact stack| |].

Lemma not_list a : invokes P linked list_p_name [VStr a] (VBool false).
Proof.
  enter_body has_list_p list_p_body. apply or_false.
  - one. enter_body has_empty_p empty_p_body. reject; [two;apply string_nil|].
    pick; literal_step.
  - one. apply string_pair.
Qed.

Lemma print_text a : invokes P linked arg_str_name [VStr a;mode_a] (VStr a).
Proof.
  enter_body has_arg_str arg_str_body. reject.
  - eapply call2; [exact stack|literal_step| |].
    + apply no_args. enter_body has_fail fail_body. literal_step.
    + apply string_symbol.
  - reject; [one;apply not_list|]. pick; [one;apply string_yes|].
    two. enter_body has_str_str str_str_body. pick; [two; apply symbol_eq|literal_step].
Qed.

Lemma app_text a : invokes P linked app_str_name [VStr a;VStr [];mode_a] (VStr a).
Proof.
  enter_body has_app_str app_str_body. eapply call2; [exact stack|two; apply print_text|literal_step|].
  pose proof (concat_text a []) as H. now rewrite app_nil_r in H.
Qed.

Lemma positive_text c cs :
  invokes P linked nonempty_name [VStr (c::cs)] (VBool true).
Proof.
  enter_body has_nonempty nonempty_body. reject; [two;apply string_eq|].
  pick; [literal_step|one;apply string_yes].
Qed.

Lemma explode_help a : invokes P linked explode_aux_name [VStr a] (chars a).
Proof.
  induction a as [|c cs IH]; enter_body has_explode_aux explode_aux_body.
  - pick; [two;apply string_eq|literal_step].
  - reject; [two;apply string_eq|]. pick; [one;apply positive_text|].
    eapply call2; [exact stack| | |apply cons_ok,core].
    + one. enter_body has_first_char first_char_body. two. apply first_text.
    + eapply call1; [exact stack|one;apply rest_text|exact IH].
Qed.

Theorem explode_text a : invokes P linked explode_name [VStr a] (chars a).
Proof.
  enter_body has_explode explode_body. eapply call1; [exact stack| |apply explode_help].
  eapply call3; [exact stack|literal_step|literal_step|literal_step|apply app_text].
Qed.
End Strings.
Print Assumptions explode_text.
