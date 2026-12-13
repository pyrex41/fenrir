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

(* Expose the physical post-state of the event on the actual continuation.
   The translation witness still requires an unchanged register file. *)
Inductive delivered l mapping rs ram p d v out : Mon unit -> Prop :=
| Delivered k a :
    translation rs p d a ->
    committed l mapping rs ram p v (k a) a ->
    out = store 8 ram (uint (physical a)) (uint v) ->
    delivered l mapping rs ram p d v out (AArch64_TranslateAddress p d true 8 >>= k).

Definition transfer l mapping rs ram p d v out :=
  stage (fun t m => t = rs /\ delivered l mapping rs ram p d v out m)
    rs (single_write p d v) nil.

Lemma transfer_run l mapping rs ram p d v out :
  transfer l mapping rs ram p d v out ->
  sexec rs (single_write p d v) rs tt.
Proof.
  intro H. eapply stage_run;[exact H|]. intros t m (->&R).
  destruct R as [k a T C E]. eapply run_bind;[exact T|exact (proj1 (proj2 C))].
Qed.

Lemma transfer_word l mapping rs ram p d v :
  word_write l mapping rs p d v -> assigned_word mapping rs p d ->
  transfer l mapping rs ram p d v (place mapping ram (uint p) (uint v)).
Proof.
  intros W (a&T&A). eapply refine_stage;[exact W|].
  intros t m (->&B). split;[reflexivity|]. destruct B as [k K].
  eapply Delivered;[exact T|exact (K a ram A)|].
  destruct A as (_&_&_&_&_&_&M&_).
  pose proof (M 0 ltac:(lia)) as E. rewrite !Z.add_0_r in E.
  unfold place. now rewrite E.
Qed.

Definition pair_trace l mapping rs ram d out :=
  let p := down (sp rs) in
  exists mid,
    transfer l mapping rs ram (low_at p) d (register_lookup R1 rs) mid /\
    transfer l mapping rs mid (high_at p) d (register_lookup R30 rs) out.

Definition saved_ram mapping rs ram :=
  let p := down (sp rs) in
  place mapping (place mapping ram (uint (low_at p)) (uint (register_lookup R1 rs)))
    (uint (high_at p)) (uint (register_lookup R30 rs)).

Theorem save_with_ram l mapping rs ram d :
  save_contract l mapping rs -> issued_pair mapping rs -> issued MemOp_STORE d ->
  pair_trace l mapping rs ram d (saved_ram mapping rs ram) /\
  sexec rs (save_rest rs d) (register_set SP_EL0 (down (sp rs)) rs) tt.
Proof.
  intros (SP&Idle&A&W1&W2) S D. destruct (S d D) as (L&H).
  pose proof (transfer_word _ _ _ ram _ _ _ (W1 d (proj1 D)) L) as First.
  pose proof (transfer_word _ _ _ (place mapping ram (uint (low_at (down (sp rs))))
    (uint (register_lookup R1 rs))) _ _ _ (W2 d (proj1 D)) H) as Second.
  split; [eexists;split;[exact First|exact Second]|].
  unfold save_rest,bind0. eapply resume3.
  - eapply run_bind;[exact (transfer_run _ _ _ _ _ _ _ _ First)|].
    eapply reaches_progress; [exact (A d _ (proj1 (proj1 D)))|].
    exact (transfer_run _ _ _ _ _ _ _ _ Second).
  - now apply push_tail.
Qed.
Print Assumptions transfer_run.
Print Assumptions transfer_word.
Print Assumptions save_with_ram.

Require Import SailLayout SailFields SailBoundaries.
Lemma saved_then_site l rs mapping ram :
  locations l rs ->
  place mapping (saved_ram mapping (push_state rs) ram) slot Image.message =
  updated mapping l ram.
Proof.
  intros (SP&_&X&Y&_&_&Lo&Hi). unfold saved_ram.
  now rewrite SP,X,Y,Lo,Hi.
Qed.

(* Starting the second operation from old RAM leaves the return
   address intact but loses the first saved word. *)
Example stale_second x y :
  let l := sample_layout x y in
  let stale := place shifted (place shifted (fun _ => 0) (spill l+8) caller)
                     slot Image.message in
  load 8 (view shifted stale) (spill l+8) = caller /\
  load 8 (view shifted stale) (spill l) = 0 /\
  load 8 (view shifted (updated shifted l (fun _ => 0))) (spill l) = 1.
Proof. vm_compute. repeat split. Qed.
Print Assumptions saved_then_site.
Print Assumptions stale_second.
