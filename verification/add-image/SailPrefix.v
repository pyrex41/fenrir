From Coq Require Import Lia.
(* A prefix may consult registers and resolve legal choices. It must
   reach exactly the given residual computation on every such branch.
   The residual computation must still be proved safe separately. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailLegal SailReadOnly.
Import Defs.
Open Scope Z.

Inductive reaches {A} (rs:regstate) (goal:Mon A) : Mon A -> Prop :=
| Here : reaches rs goal goal
| Consult T (r:register T) ak k :
    reaches rs goal (k (register_lookup r rs)) ->
    reaches rs goal (Interface.Next (Interface.RegRead r ak) k)
| Decide ty k :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> reaches rs goal (k v)) ->
    reaches rs goal (Interface.Next (Interface.Choose ty) k).

Lemma reaches_bind A B rs P (m:Mon A) (k:A -> Mon B) goal :
  reads rs P m -> (forall a,P a -> reaches rs goal (k a)) ->
  reaches rs goal (m >>= k).
Proof.
  intros H K. induction H.
  - now apply K.
  - apply Consult. assumption.
  - apply Decide; assumption.
Qed.

Lemma reaches_progress A rs (goal m:Mon A) t v :
  reaches rs goal m -> sexec rs goal t v -> sexec rs m t v.
Proof.
  intros H E. induction H as [|T r ak k S IH|ty k [a C] S IH].
  - exact E.
  - now apply SRead.
  - eapply SChoose. exact (IH a C).
Qed.

Lemma reaches_safe A rs (goal m:Mon A) ws :
  reaches rs goal m -> permitted rs goal ws -> permitted rs m ws.
Proof.
  intros H E. induction H; [assumption|now apply Get|now apply Pick].
Qed.

Lemma pick_present rs T (x:T) xs :
  reads rs (fun _ => True) (internal_pick (cons x xs)).
Proof.
  unfold internal_pick,choose_from_list,choose_range.
  apply Select.
  - exists 0. cbn [choose_prop choose_type List.length]. lia.
  - intros i I. destruct (valid_pick _ (cons x xs) i I) as (v&E).
    sx_cbn. rewrite E. apply Returns. exact Logic.I.
Qed.

Lemma undef_constraint rs : reads rs (fun _ => True) (undefined_Constraint tt).
Proof. unfold undefined_Constraint. apply pick_present. Qed.

Lemma undef_flag rs : reads rs (fun _ => True) (undefined_bool tt).
Proof. read_tree. exact I. Qed.

Lemma undef_word rs : reads rs (fun _ => True) (undefined_bitvector 64).
Proof. read_tree. exact I. Qed.
Print Assumptions reaches_bind.
Print Assumptions reaches_progress.
Print Assumptions reaches_safe.
Print Assumptions pick_present.
Print Assumptions undef_constraint.
Print Assumptions undef_flag.
Print Assumptions undef_word.
