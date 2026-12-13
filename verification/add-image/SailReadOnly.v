(* An effect judgment for read-only parts of the compiler proof. It
   excludes changes to the machine state, memory and exceptions. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailLegal.
Import Defs.
Open Scope Z.

Inductive reads {A} (rs:regstate) (P:A -> Prop) : Mon A -> Prop :=
| Returns a : P a -> reads rs P (Interface.Ret a)
| Lookup T (r:register T) ak k :
    reads rs P (k (register_lookup r rs)) ->
    reads rs P (Interface.Next (Interface.RegRead r ak) k)
| Select ty k :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> reads rs P (k v)) ->
    reads rs P (Interface.Next (Interface.Choose ty) k).

Lemma reads_safe A rs P (m:Mon A) : reads rs P m -> permitted rs m nil.
Proof.
  intro H. induction H; [constructor|now apply Get|now apply Pick].
Qed.

Lemma reads_progress A rs P (m:Mon A) :
  reads rs P m -> exists a, sexec rs m rs a /\ P a.
Proof.
  intro H. induction H as [a R|T r ak k S [a [Run R]]|ty k [v V] All IH].
  - exists a. split; [constructor|exact R].
  - exists a. split; [now apply SRead|exact R].
  - destruct (IH v V) as (a&Run&R). exists a. split; [eapply SChoose;exact Run|exact R].
Qed.

Lemma reads_bind A B rs P Q (m:Mon A) (k:A -> Mon B) :
  reads rs P m -> (forall a,P a -> reads rs Q (k a)) ->
  reads rs Q (m >>= k).
Proof.
  intros H K. induction H.
  - now apply K.
  - apply Lookup. assumption.
  - apply Select; assumption.
Qed.
Print Assumptions reads_safe.
Print Assumptions reads_progress.
Print Assumptions reads_bind.

Ltac read_step :=
  sx_cbn; sx_rw; sx_cbn;
  match goal with
  | |- reads ?rs ?P ?m =>
    let t := eval hnf in m in change (reads rs P t);
    lazymatch t with
    | Interface.Ret _ => apply Returns
    | Interface.Next (Interface.RegRead _ _) _ => apply Lookup
    | Interface.Next (Interface.Choose _) _ =>
      apply Select; [first [exists 0; vm_compute;split;congruence |
                            exists inhabitant; exact I] | intros ? ?]
    end
  end.
Ltac read_tree := repeat read_step.
