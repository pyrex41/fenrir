(* A comparison proof on the installed code, using the kernel list proofs. *)
Require Import Machine Carry Terms Borrow Bounds CompareTerms Lists Order.
Open Scope Z_scope.

Section Compare.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis prim : forall p, installed s p.
Hypothesis msd_def : user s msd_name msd_params msd_body.
Hypothesis by_size_def : user s by_size_name by_size_params by_size_body.
Hypothesis cmp_def : user s cmp_name cmp_params cmp_body.
Hypothesis rev_aux_def : user s rev_aux_name rev_aux_params rev_aux_body.
Hypothesis reverse_def : user s reverse_name reverse_params reverse_body.
Hypothesis size_aux_def : user s size_aux_name size_aux_params size_aux_body.
Hypothesis size_def : user s size_name size_params size_body.

Lemma cmp_lt a b flag : (a <? b) = flag ->
  invokes P s (t "<") [int a;int b] (VBool flag).
Proof. intros <-. apply lt_ok, prim. Qed.
Lemma cmp_gt a b flag : (a >? b) = flag ->
  invokes P s (t ">") [int a;int b] (VBool flag).
Proof. intros <-. apply gt_ok, prim. Qed.

Ltac operand :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|operand|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|operand|operand|
        first [apply nil_ok;apply prim|apply not_nil_ok;apply prim|
          apply cmp_lt; first [apply Z.ltb_lt;lia|apply Z.ltb_ge;lia]|
          apply cmp_gt; first [apply Z.gtb_lt;lia|apply Bool.not_true_is_false;rewrite Z.gtb_lt;lia]]]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|operand]]| eapply both; [exact stack|operand|operand]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) =>
      eapply both; [exact stack|operand|operand]
  | _ => apply literal; reflexivity
  end.
Ltac miss := eapply skip_case; [exact stack|operand|].
Ltac hit := eapply select_case; [exact stack|operand|].
Ltac start_msd := eapply enter; [exact msd_def|reflexivity|]; unfold msd_body.

Theorem msd_correct xs ys :
  digits xs -> digits ys -> List.length xs = List.length ys ->
  exists z, order (msvalue xs) (msvalue ys) z /\
            invokes P s msd_name [encoded xs;encoded ys] (int z).
Proof.
  revert ys. induction xs as [|x xs IH]; intros [|y ys] X Y L; try discriminate.
  - exists 0. split; [right;left;split;reflexivity|]. start_msd. hit. operand.
  - inversion X; inversion Y; subst. injection L as L.
    destruct (Z.lt_trichotomy x y) as [Less|[Same|More]].
    + exists (-1). split; [left; split; [now apply head_lt|reflexivity]|].
      start_msd. miss. hit. operand.
    + subst y. destruct (IH ys ltac:(assumption) ltac:(assumption) L) as [z [Cmp R]].
      exists z. split; [now apply equal_heads|].
      start_msd. miss. miss. miss. hit. eapply call2; [exact stack|operand|operand|exact R].
    + exists 1. split; [right;right;split; [apply head_lt;auto|reflexivity]|].
      start_msd. miss. miss. hit. operand.
Qed.

Definition width xs := int (Z.of_nat (List.length (xs:list Z))).
Ltac start_size := eapply enter; [exact by_size_def|reflexivity|]; unfold by_size_body.

Lemma compare_size xs ys : stripped xs -> stripped ys ->
  exists z, order (magnitude xs) (magnitude ys) z /\
            invokes P s by_size_name [width xs;width ys;encoded xs;encoded ys] (int z).
Proof.
  intros X Y. destruct (Nat.lt_trichotomy (List.length xs) (List.length ys)) as [L|[E|G]].
  - exists (-1). split; [left; split; [apply shorter; [exact (proj1 X)|exact Y|exact L]|reflexivity]|].
    start_size. hit. operand.
  - destruct (msd_correct (rev xs) (rev ys) (Forall_rev (proj1 X)) (Forall_rev (proj1 Y))
      ltac:(now rewrite !rev_length)) as [z [O R]].
    unfold msvalue in O. rewrite !rev_involutive in O. exists z. split; [exact O|].
    start_size. miss. miss. hit.
    eapply call2; [exact stack| | |exact R].
    all: eapply call1; [exact stack|operand|apply reverse_digits;assumption].
  - exists 1. split; [right;right;split;
        [apply shorter; [exact (proj1 Y)|exact X|exact G]|reflexivity]|].
    start_size. miss. hit. operand.
Qed.

Lemma call4 rho f a b c d u w z q v :
  runs P s rho a u -> runs P s rho b w -> runs P s rho c z -> runs P s rho d q ->
  invokes P s f [u;w;z;q] v -> runs P s rho (ECall f [a;b;c;d]) v.
Proof.
  intros A B C D F k Phi h T.
  eapply term_tau; [cbn [next ctl kont mem eval_move]; unfold push; rewrite stack;reflexivity|].
  apply A. eapply term_tau; [reflexivity|]. apply B. eapply term_tau; [reflexivity|].
  apply C. eapply term_tau; [reflexivity|]. apply D.
  eapply term_next; [|apply F;exact T]. reflexivity.
Qed.

Theorem compare_correct xs ys : stripped xs -> stripped ys ->
  exists z, order (magnitude xs) (magnitude ys) z /\
            invokes P s cmp_name [encoded xs;encoded ys] (int z).
Proof.
  intros X Y. destruct (compare_size xs ys X Y) as [z [O R]].
  exists z. split; [exact O|].
  eapply enter; [exact cmp_def|reflexivity|]. unfold cmp_body.
  eapply call4; [ | |operand|operand|exact R].
  all: eapply call1; [exact stack|operand|apply size_digits;assumption].
Qed.

Lemma comparison_premise xs ys : stripped xs -> stripped ys -> compares P s xs ys.
Proof.
  intros X Y. destruct (compare_correct xs ys X Y) as [z [O R]].
  exists z. split; [exact R|]. unfold order in O.
  apply Bool.eq_true_iff_eq. rewrite !Z.leb_le. lia.
Qed.

Hypothesis upper_def : user s upper_name upper_params upper_body.
Hypothesis lower_def : user s lower_name lower_params lower_body.
Hypothesis fits_def : user s fits_name fits_params fits_body.

Theorem upper_checked xs : stripped xs ->
  invokes P s fits_name [signed 1 xs] (VBool (magnitude xs <=? 9223372036854775807)).
Proof.
  intros X. apply fits_positive; try assumption. apply comparison_premise; [exact X|].
  split; [unfold max_digits,digits; repeat constructor; lia|cbn;lia].
Qed.

Theorem lower_checked xs : stripped xs ->
  invokes P s fits_name [signed (-1) xs] (VBool (magnitude xs <=? 9223372036854775808)).
Proof.
  intros X. apply fits_negative; try assumption. apply comparison_premise; [exact X|].
  split; [unfold min_digits,digits; repeat constructor; lia|cbn;lia].
Qed.
End Compare.
Print Assumptions compare_correct.
Print Assumptions upper_checked.
Print Assumptions lower_checked.
