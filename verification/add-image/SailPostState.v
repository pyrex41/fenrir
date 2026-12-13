(* Combine word theorems at the continuation of each decoded reporter
   instruction. Runs require actual translation witnesses. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds BuriArm.BuriArmPC.
Require Import SailNext SailRetry SailCall SailTrap SailReporter SailSpill SailTransfer
  SailStage SailAccess SailDescriptor SailReadOnly SailPrefix SailSingle SailFirst
  SailIssue SailStackRequests SailStore SailCommit SailTranslate SailReceive SailReply SailWordStep.
Import Defs.
Open Scope Z.
Require Import SailActions.
Require Import SailPosted SailFinish SailIssued SailSaveStage SailRam.
Require Import SailSequential.

(* The translation chooses the register file seen by the actual
   continuation. Both the translation and RAM reply share that file. *)
Inductive posted_state l mapping rs ram p d v next out : Mon unit -> Prop :=
| PostState k a :
    sexec rs (AArch64_TranslateAddress p d true 8) next a ->
    admissible mapping p a ->
    committed l mapping next ram p v (k a) a ->
    out = store 8 ram (uint (physical a)) (uint v) ->
    posted_state l mapping rs ram p d v next out
      (AArch64_TranslateAddress p d true 8 >>= k).

Definition write_step l mapping rs ram p d v next out :=
  stage (fun t m => t = rs /\ posted_state l mapping rs ram p d v next out m)
    rs (single_write p d v) nil.

Definition translates_to mapping rs p d next :=
  exists a, sexec rs (AArch64_TranslateAddress p d true 8) next a /\
            admissible mapping p a.

Lemma step_run l mapping rs ram p d v next out :
  write_step l mapping rs ram p d v next out ->
  sexec rs (single_write p d v) next tt.
Proof.
  intro H. eapply stage_run;[exact H|]. intros t m (->&R).
  destruct R as [k a T A C E]. eapply run_bind;[exact T|exact (proj1 (proj2 C))].
Qed.

Lemma step_word l mapping rs ram p d v next :
  plain rs -> quiet next -> IsAligned__1 p 8 = true ->
  word_ok l (uint p) (uint v) -> translates_to mapping rs p d next ->
  write_step l mapping rs ram p d v next (place mapping ram (uint p) (uint v)).
Proof.
  intros P Q B W (a&T&A).
  eapply refine_stage;[exact (write_translation _ _ d v P B)|].
  intros t m (->&R). split;[reflexivity|]. destruct R as [k K].
  eapply PostState;[exact T|exact A| |].
  - eapply finish_word;[exact W|exact A|exact (K a next Q (proj1 A))].
  - destruct A as (_&_&_&_&_&_&M&_).
    pose proof (M 0 ltac:(lia)) as E. rewrite !Z.add_0_r in E.
    unfold place. now rewrite E.
Qed.

Definition linked_steps l mapping rs ram d mid final out :=
  let p := down (sp rs) in
  exists bytes,
    write_step l mapping rs ram (low_at p) d (register_lookup R1 rs) mid bytes /\
    write_step l mapping mid bytes (high_at p) d (register_lookup R30 rs) final out.

Lemma linked_run l mapping rs ram d mid final out :
  linked_steps l mapping rs ram d mid final out ->
  aligned_write mid (high_at (down (sp rs))) ->
  AccessDescriptor_acctype d = AccessType_GPR ->
  sp0 final -> register_lookup SPESampleInFlight final = false ->
  sexec rs (save_rest rs d) (register_set SP_EL0 (down (sp rs)) final) tt.
Proof.
  intros (bytes&L&H) A D SP Idle. unfold save_rest,bind0. eapply resume3.
  - eapply run_bind; [exact (step_run _ _ _ _ _ _ _ _ _ L)|].
    eapply reaches_progress; [exact (A d _ D)|].
    exact (step_run _ _ _ _ _ _ _ _ _ H).
  - now apply push_tail.
Qed.
Print Assumptions step_run.
Print Assumptions step_word.
Print Assumptions linked_run.
