(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.
Require Import BuriArm.BuriArmDecode SailCall SailTransfer SailStackPath SailAccess SailLabels SailGpr SailStage SailIssue.
Require Import BuriArm.BuriArmSeq BuriArm.BuriArmAdds SailSingle SailDescriptor SailPrefix.
Require Import SailStageOne SailParameters SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.

(* Keep the field proved by the actual descriptor producer through decode.
   This avoids demanding a translation for descriptors it cannot issue. *)
Definition selected_save initial rs (m:Mon unit) :=
  rs = initial /\ exists d, issued MemOp_STORE d /\ m = save_rest rs d.

Lemma save_selected rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs -> aligned_write rs (add_vec_int (down (sp rs)) 0) ->
  stage (selected_save rs) rs push nil.
Proof.
  intros U L H (_&F) W.
  unfold push.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (generated_access rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite subrange_full_64. apply Inspect. rewrite subrange_full_64.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. exact (W d (register_lookup R1 rs) (proj1 (proj1 D))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.

Definition routed_save rs :=
  stage (selected_save (mark_pair 616 rs)) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).

Lemma decoded_selected rs : stack_ready rs ->
  IsAligned__1 (add_vec_int (down (sp rs)) 0) 8 = true -> routed_save rs.
Proof.
  intros H A. destruct (mark_ready 616 _ H) as (U&L&I&F&R&P).
  unfold routed_save. rewrite push_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update. apply save_selected;[exact U|exact L|exact I|exact F|].
  apply can_store; [exact R|]. fold (mark_pair 616 rs). now rewrite P.
Qed.

Definition assigned_word mapping rs p d :=
  exists a, translation rs p d a /\ admissible mapping p a.
Definition issued_pair mapping rs :=
  let p := down (sp rs) in
  forall d, issued MemOp_STORE d ->
    assigned_word mapping rs (low_at p) d /\ assigned_word mapping rs (high_at p) d.

Lemma run_issued l mapping rs d :
  save_contract l mapping rs -> issued_pair mapping rs -> issued MemOp_STORE d ->
  sexec rs (save_rest rs d) (register_set SP_EL0 (down (sp rs)) rs) tt.
Proof.
  intros (SP&Idle&A&W1&W2) S D.
  destruct (S d D) as ((a&T&OK)&(b&U&Good)).
  pose proof (store_run _ _ _ _ _ _ _ (W1 d (proj1 D)) T OK) as First.
  pose proof (store_run _ _ _ _ _ _ _ (W2 d (proj1 D)) U Good) as Second.
  pose proof (reaches_progress _ _ _ _ _ _ (A d _ (proj1 (proj1 D))) Second) as Next.
  unfold save_rest,bind0. eapply resume3.
  - eapply run_bind;[exact First|exact Next].
  - now apply push_tail.
Qed.

Lemma extend_stage A rs P (Q:regstate -> Mon A -> Prop) m ws :
  stage P rs m ws -> (forall t rest, P t rest -> stage Q t rest nil) ->
  stage Q rs m ws.
Proof.
  intros H K. induction H; [now apply K|now apply Inspect|now apply Update|now apply Resolve].
Qed.

Definition step_to_s1 rs p d :=
  stage (fun t m => t = rs /\ at_full p d m) rs (AArch64_TranslateAddress p d true 8) nil /\
  stage (fun t m => t = rs /\ at_first p d m) rs (AArch64_FullTranslate p d true) nil /\
  forall f, stage (fun t m => t = rs /\ at_params p d m) rs
    (AArch64_S1Translate f Regime_EL10 p true d) nil.

Lemma translation_steps rs p op d :
  route_ready rs -> issued op d -> step_to_s1 rs p d.
Proof.
  intros Q D. split; [exact (lead_in _ _ _ Q (proj1 (proj2 (proj1 D))))|].
  split; [exact (full_path _ _ _ _ Q D)|]. intro f.
  eapply extend_stage;[exact (disabled_path _ _ _ _ Q (proj1 (proj1 D)))|].
  intros t m (->&->). apply before_params.
Qed.

Definition save_evidence l mapping rs :=
  let t := mark_pair 616 rs in let p := down (sp t) in
  routed_save rs /\ save_contract l mapping t /\
  (forall d, issued MemOp_STORE d -> step_to_s1 t (low_at p) d /\ step_to_s1 t (high_at p) d) /\
  (issued_pair mapping t ->
    sexec (reset rs) (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8))
      (register_set SP_EL0 p t) tt).

Lemma connect_save l mapping rs :
  routed_save rs -> save_contract l mapping (mark_pair 616 rs) ->
  route_ready (mark_pair 616 rs) -> save_evidence l mapping rs.
Proof.
  intros R C Q. split;[exact R|]. split;[exact C|]. split.
  - intros d D. split;exact (translation_steps _ _ _ _ Q D).
  - intro S. eapply stage_run;[exact R|]. intros t m (->&d&D&->).
    exact (run_issued _ _ _ _ C S D).
Qed.

Print Assumptions save_selected.
Print Assumptions decoded_selected.
Print Assumptions run_issued.
Print Assumptions extend_stage.
Print Assumptions translation_steps.
Print Assumptions connect_save.
