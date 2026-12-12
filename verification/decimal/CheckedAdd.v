(* Total checked addition at the actual tc0.arithmetic KLambda entry point.
   Quantified over canonical signed I64 text, never host-sized integers. *)
Require Import Link Strings DigitMap TextIO.
Open Scope Z_scope.

Definition I64 z := -9223372036854775808 <= z <= 9223372036854775807.
Definition in_range z := ((-9223372036854775808 <=? z) && (z <=? 9223372036854775807))%bool.
Lemma in_range_spec z : in_range z = true <-> I64 z.
Proof. unfold in_range,I64. rewrite Bool.andb_true_iff,!Z.leb_le. tauto. Qed.

Definition represents (x : text) z :=
  I64 z /\ exists sign ds, canonical sign ds /\ z = sign * magnitude ds /\ x = spelling sign ds.
Definition parameters a b :=
  [VSym (t "add"); VCons (VStr a) (VCons (VStr b) VNil)].
Definition correct sum result :=
  (I64 sum /\ exists str, represents str sum /\ result = success str) \/
  (~ I64 sum /\ result = overflow).

Section Addition.
Variable P : profile.
Hypothesis stack : stack_limit P = None.

Lemma fits_signed sign ds : canonical sign ds ->
  invokes P linked fits_name [signed sign ds] (VBool (in_range (sign*magnitude ds))).
Proof.
  intros [D [-> | [-> G]]]; pose proof (digit_range ds (proj1 D)) as Nonnegative.
  - replace (in_range (1*magnitude ds)) with (magnitude ds <=? 9223372036854775807)
      by (apply Bool.eq_true_iff_eq;rewrite Z.leb_le,in_range_spec;unfold I64;lia).
    apply upper_checked;auto with definitions.
  - replace (in_range (-1*magnitude ds)) with (magnitude ds <=? 9223372036854775808)
      by (apply Bool.eq_true_iff_eq;rewrite Z.leb_le,in_range_spec;unfold I64;lia).
    apply lower_checked;auto with definitions.
Qed.

Lemma checked_signed sign ds : canonical sign ds ->
  exists v, correct (sign*magnitude ds) v /\
            invokes P linked checked_name [signed sign ds] v.
Proof.
  intros D.
  pose proof (checked_branch P linked stack core has_checked (signed sign ds)
    (in_range (sign*magnitude ds)) (spelling sign ds) (fits_signed sign ds D)
    (fun _ => show_correct P stack sign ds D)) as R.
  destruct (in_range (sign*magnitude ds)) eqn:E.
  - exists (success (spelling sign ds)). split; [|exact R].
    apply in_range_spec in E. left. split; [exact E|].
    exists (spelling sign ds). split; [|reflexivity].
    split; [exact E|]. exists sign,ds. auto.
  - exists overflow. split; [right|exact R].
    split; [rewrite <- in_range_spec;congruence|reflexivity].
Qed.

Ltac operand :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|operand|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply core]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|operand|operand|first [apply nil_ok,core|apply symbol_eq]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both; [exact stack|operand|operand]
  | _ => apply literal;reflexivity
  end.

Theorem arithmetic_signed a b x y : represents a x -> represents b y ->
  exists v, correct (x+y) v /\ invokes P linked arithmetic_name (parameters a b) v.
Proof.
  intros [_ [u [xs [X [-> ->]]]]] [_ [w [ys [Y [-> ->]]]]].
  destruct (signed_sum P linked stack core has_add has_rev_aux has_reverse has_size_aux has_size
    has_drop has_strip has_carry has_borrow has_plus_mag has_minus_mag has_msd has_by_size has_cmp
    u xs w ys X Y) as [z [zs [Z [M R]]]].
  destruct (checked_signed z zs Z) as [v [C V]].
  exists v. split; [now rewrite <- M|].
  eapply enter; [exact has_arithmetic|reflexivity|]. unfold arithmetic_body.
  eapply select_case; [exact stack|operand|].
  eapply call1; [exact stack| |exact V].
  eapply call2; [exact stack| | |exact R].
  - eapply call1; [exact stack|operand|exact (parse_correct P stack _ _ X)].
  - eapply call1; [exact stack|operand|exact (parse_correct P stack _ _ Y)].
Qed.

Theorem checked_add_total a b x y : represents a x -> represents b y ->
  exists v, correct (x+y) v /\
    app_sem P (fun _ => False) Total (VPartial arithmetic_name []) (parameters a b)
      (fun s => s = linked) (fun r s t => r = v /\ s = linked /\ t = [])
      (fun _ _ _ => False).
Proof.
  intros X Y. destruct (arithmetic_signed a b x y X Y) as [v [C R]].
  exists v. split; [exact C|now apply total_call].
Qed.

Theorem checked_add_run W respond tick (world : W) a b x y :
  represents a x -> represents b y ->
  exists n v, correct (x+y) v /\
    krun P W respond tick n
      (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) world =
    VDone [] (Normal v).
Proof.
  intros X Y. destruct (arithmetic_signed a b x y X Y) as [v [C R]].
  pose (end_state := fun (t : trace) (o : kl_outcome) => t = [] /\ o = Normal v).
  specialize (R [] end_state [] ltac:(eapply term_final; [reflexivity|split;reflexivity])).
  destruct (term_run P W respond tick end_state [] _ world R) as [n [t [o [A [B F]]]]].
  cbn in B. subst t o. exists n,v. auto.
Qed.
End Addition.
Print Assumptions checked_add_total.
Print Assumptions checked_add_run.

(* The successful text above is uniquely specified by the integer sum. *)
Lemma stripped_tail d ds : stripped (d::ds) -> stripped ds.
Proof.
  intros [D Top]. split; [inversion D; assumption|].
  cbn [rev] in Top. destruct (rev ds); [exact I|exact Top].
Qed.

Lemma magnitude_unique xs ys : stripped xs -> stripped ys -> magnitude xs = magnitude ys -> xs = ys.
Proof.
  revert ys. induction xs as [|x xs IH]; intros [|y ys] X Y E.
  - reflexivity.
  - pose proof (positive_stripped y ys Y). cbn [magnitude] in E. change (0 = magnitude (y::ys)) in E. lia.
  - pose proof (positive_stripped x xs X). change (magnitude (x::xs) = 0) in E. lia.
  - pose proof (stripped_tail _ _ X) as Tx. pose proof (stripped_tail _ _ Y) as Ty.
    destruct X as [Dx _]. destruct Y as [Dy _]. inversion Dx; inversion Dy;subst.
    cbn [magnitude] in E. f_equal; [lia|apply IH; [exact Tx|exact Ty|lia]].
Qed.
Theorem unique_spelling a b z : represents a z -> represents b z -> a = b.
Proof.
  intros [_ [u [xs [[X U] [E ->]]]]] [_ [v [ys [[Y V] [F ->]]]]].
  pose proof (digit_range xs (proj1 X)). pose proof (digit_range ys (proj1 Y)).
  assert (u = v) by nia. subst v.
  assert (xs = ys) by (apply magnitude_unique;[exact X|exact Y|nia]).
  now subst ys.
Qed.

Theorem overflow_iff z r : correct z r -> (r = overflow <-> ~ I64 z).
Proof.
  intros [[B [str [_ ->]]]|[N ->]]; split; intros H; try discriminate; tauto.
Qed.
Print Assumptions unique_spelling.
Print Assumptions overflow_iff.
