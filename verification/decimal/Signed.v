Require Import Machine CarryTerm Carry Terms Borrow Bounds CompareTerms Lists Order
  Compare SumTerms Magnitudes.
Open Scope Z_scope.

(* Unique sign of zero. Magnitudes are little endian without high zeroes. *)
Definition canonical sign ds :=
  stripped ds /\ (sign = 1 \/ (sign = -1 /\ 0 < magnitude ds)).

Section Signed.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis prim : forall p, installed s p.
Hypothesis add_def : user s add_name add_params add_body.

Lemma signs a b flag : (a =? b) = flag ->
  invokes P s (t "=") [int a;int b] (VBool flag).
Proof. intros <-. apply eq_ok,prim. Qed.

Ltac atom_step := apply literal;reflexivity.
Ltac field :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|field|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|field|field|
        first [apply nil_ok;apply prim|apply cons_ok;apply prim|apply eq_ok;apply prim|
               apply gt_ok;apply prim|apply signs;first [apply Z.eqb_eq;lia|apply Z.eqb_neq;lia]]]
  | |- runs _ _ _ (EAnd _ _) (VBool _) => eapply both; [exact stack|field|field]
  | _ => atom_step
  end.
Ltac make_cons := eapply call2; [exact stack| | |apply cons_ok,prim].
Ltac with_result R :=
  make_cons; [field|]; make_cons; [ |field]; eapply call2; [exact stack|field|field|exact R].
Ltac start_sum := eapply enter; [exact add_def|reflexivity|]; unfold add_body.
Ltac different Cmp :=
  start_sum; eapply skip_case; [exact stack|field|]; eapply select_case; [exact stack|field|];
  eapply binding; [exact stack|eapply call2; [exact stack|field|field|exact Cmp]|].
Ltac choose b := eapply branch with (test:=b); [exact stack|field|]; cbn iota.

Definition added a xs b ys c zs :=
  invokes P s add_name [signed a xs;signed b ys] (signed c zs).

Lemma sum_same a xs ys zs :
  invokes P s plus_mag_name [encoded xs;encoded ys] (encoded zs) ->
  added a xs a ys a zs.
Proof.
  intros R. unfold added. start_sum.
  eapply select_case; [exact stack|field|]. with_result R.
Qed.

Lemma sum_zero a xs b ys : a <> b ->
  invokes P s cmp_name [encoded xs;encoded ys] (int 0) ->
  added a xs b ys 1 [].
Proof. intros N C. unfold added. different C. choose true. field. Qed.
Lemma sum_first a xs b ys zs : a <> b ->
  invokes P s cmp_name [encoded xs;encoded ys] (int 1) ->
  invokes P s minus_mag_name [encoded xs;encoded ys] (encoded zs) ->
  added a xs b ys a zs.
Proof. intros N C R. unfold added. different C. choose false. choose true. with_result R. Qed.
Lemma sum_second a xs b ys zs : a <> b ->
  invokes P s cmp_name [encoded xs;encoded ys] (int (-1)) ->
  invokes P s minus_mag_name [encoded ys;encoded xs] (encoded zs) ->
  added a xs b ys b zs.
Proof. intros N C R. unfold added. different C. choose false. choose false. with_result R. Qed.

Hypothesis rev_aux_def : user s rev_aux_name rev_aux_params rev_aux_body.
Hypothesis reverse_def : user s reverse_name reverse_params reverse_body.
Hypothesis size_aux_def : user s size_aux_name size_aux_params size_aux_body.
Hypothesis size_def : user s size_name size_params size_body.
Hypothesis drop_def : user s drop_name drop_params drop_body.
Hypothesis strip_def : user s strip_name strip_params strip_body.
Hypothesis carry_def : user s carry_name carry_params carry_body.
Hypothesis borrow_def : user s borrow_name borrow_params borrow_body.
Hypothesis plus_def : user s plus_mag_name plus_mag_params plus_mag_body.
Hypothesis minus_def : user s minus_mag_name minus_mag_params minus_mag_body.
Hypothesis msd_def : user s msd_name msd_params msd_body.
Hypothesis by_size_def : user s by_size_name by_size_params by_size_body.
Hypothesis cmp_def : user s cmp_name cmp_params cmp_body.

Theorem signed_sum a xs b ys : canonical a xs -> canonical b ys ->
  exists c zs, canonical c zs /\ c * magnitude zs = a * magnitude xs + b * magnitude ys /\
               added a xs b ys c zs.
Proof.
  intros [X A] [Y B].
  pose proof (digit_range xs (proj1 X)) as DX.
  pose proof (digit_range ys (proj1 Y)) as DY.
  destruct (Z.eq_dec a b) as [E|N].
  - subst b. destruct (plus_correct P s stack prim rev_aux_def reverse_def drop_def strip_def
      carry_def plus_def xs ys (proj1 X) (proj1 Y)) as [zs [D [M R]]].
    exists a,zs. split; [split; [exact D|lia]|]. split; [nia|now apply sum_same].
  - destruct (compare_correct P s stack prim msd_def by_size_def cmp_def rev_aux_def reverse_def
      size_aux_def size_def xs ys X Y) as [z [O C]].
    destruct O as [[L E]|[[L E]|[L E]]]; subst z.
    + destruct (minus_correct P s stack prim rev_aux_def reverse_def drop_def strip_def
        borrow_def minus_def ys xs Y X ltac:(lia)) as [zs [D [M R]]].
      exists b,zs. split; [split; [exact D|lia]|]. split; [nia|now apply sum_second].
    + exists 1,[]. split; [split; [split; [constructor|exact I]|auto]|].
      split; [cbn [magnitude];nia|now apply sum_zero].
    + destruct (minus_correct P s stack prim rev_aux_def reverse_def drop_def strip_def
        borrow_def minus_def xs ys X Y ltac:(lia)) as [zs [D [M R]]].
      exists a,zs. split; [split; [exact D|lia]|]. split; [nia|now apply sum_first].
Qed.
End Signed.
Print Assumptions signed_sum.
