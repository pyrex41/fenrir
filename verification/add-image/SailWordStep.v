(* Conditional word semantics for the compiler proof. Record the exact
   model translation computation. An execution of that computation
   returning a usable descriptor is an explicit, separate hypothesis. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Require Import SailPrefix SailReadOnly SailStage SailSingle SailPosted SailTranslate
  SailCommit SailReceive SailReply.
Import Defs.
Open Scope Z.

Lemma refine_stage A rs (m:Mon A) ws P (Q:regstate -> Mon A -> Prop) :
  stage P rs m ws ->
  (forall t rest, P t rest -> Q t rest) -> stage Q rs m ws.
Proof.
  intros H K. induction H.
  - apply Stop. now apply K.
  - now apply Inspect.
  - now apply Update.
  - now apply Resolve.
Qed.

Definition translation rs p d a := sexec rs (AArch64_TranslateAddress p d true 8) rs a.

Inductive write_boundary l mapping rs p d v : Mon unit -> Prop :=
| WriteAt k :
    (forall a ram, admissible mapping p a -> committed l mapping rs ram p v (k a) a) ->
    write_boundary l mapping rs p d v (AArch64_TranslateAddress p d true 8 >>= k).

Inductive read_boundary mapping rs p d : Mon (mword 64) -> Prop :=
| ReadAt k :
    (forall a, readable mapping p a ->
       reaches rs (fetch_word a d) (k a) /\ requested a d (fetch_word a d)) ->
    read_boundary mapping rs p d (AArch64_TranslateAddress p d true 8 >>= k).

Definition word_write l mapping rs p d v :=
  stage (fun t m => t = rs /\ write_boundary l mapping rs p d v m)
    rs (single_write p d v) nil.

Definition word_read mapping rs p d :=
  stage (fun t m => t = rs /\ read_boundary mapping rs p d m) rs (fetch_raw p d) nil.

Lemma store_path l mapping rs p d v :
  plain rs -> quiet rs -> IsAligned__1 p 8 = true ->
  word_ok l (uint p) (uint v) -> word_write l mapping rs p d v.
Proof.
  intros P Q A W. eapply refine_stage; [exact (write_translation _ _ _ _ P A)|].
  intros t m (->&H). split; [reflexivity|]. destruct H as [k R].
  apply WriteAt. intros a ram E. eapply finish_word;[exact W|exact E|].
  exact (R a rs Q (proj1 E)).
Qed.

Lemma load_path mapping rs p d :
  plain rs -> quiet rs -> IsAligned__1 p 8 = true -> word_read mapping rs p d.
Proof.
  intros P Q A. eapply refine_stage; [exact (read_translation _ _ _ P A)|].
  intros t m (->&H). split; [reflexivity|]. destruct H as [k R].
  apply ReadAt. intros a E. split;[exact (R a rs Q (proj1 (proj1 E)))|].
  apply read_event. exact (proj2 E).
Qed.

Lemma store_run l mapping rs p d v a :
  word_write l mapping rs p d v -> translation rs p d a -> admissible mapping p a ->
  sexec rs (single_write p d v) rs tt.
Proof.
  intros H T E. eapply stage_run;[exact H|]. intros t m (->&R).
  destruct R as [k W]. eapply run_bind; [exact T|].
  exact (proj1 (proj2 (W a (fun _ => 0) E))).
Qed.

Lemma load_run mapping rs p d a ram v :
  word_read mapping rs p d -> translation rs p d a -> readable mapping p a ->
  load 8 (view mapping ram) (uint p) = uint v -> sexec rs (fetch_raw p d) rs v.
Proof.
  intros H T E W. eapply stage_run; [exact H|]. intros t m (->&R).
  destruct R as [k F]. eapply run_bind; [exact T|].
  destruct (F a E) as (A&B). eapply reaches_progress; [exact A|].
  exact (proj2 (answer ram _ _ _ _ _ _ rs B E W)).
Qed.
Print Assumptions refine_stage.
Print Assumptions store_path.
Print Assumptions load_path.
Print Assumptions store_run.
Print Assumptions load_run.
