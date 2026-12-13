(* Separate the proof of translation from the access width. *)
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
Require Import SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.
Require Import SailRegime SailWidth SailInitWidth SailEntryWidth SailWidthCase
  SailSaveStage SailArithmetic FrameBytes.
Require Import SailCandidate SailWalkRequest.
Require Import SailWalkSave SailBoundaries SailRam SailParameters SailStageOne SailBlankAddress.
Require Import TagIdentity SailAlignmentCheck.

Require Import SailPosted.
Require Import CheckedOutput.
Require Import TranslateChecked FullAddressProof SampleWalks SailGuardDelta
  SailPostState SailSequential SailBacking.
Require Import CleanCover SamplePair.

Require Import CleanModel SailContext.
Lemma clean_any_size size {op : MemOp} rs d :
  plain_gpr op d -> clean_profile rs ->
  forall p, reads rs (clean_fault d) (AArch64_CheckDebug p d size).
Proof.
  intros (((Kind&_)&_)&_) (G&H&Gen&Halt&Cover) p.
  unfold AArch64_CheckDebug,undefined_SecurityState.
  discard_field. discard_field.
  eapply reads_bind;[apply starts_clean|]. intros f F.
  discard_field. rewrite Kind.
  eapply reads_bind with (P:=fun b => exists g, G g /\ b = andb g (enabled_bit rs)).
  { unfold and_boolM. eapply reads_bind;[exact Gen|]. intros g P.
    destruct g.
    - apply Lookup. apply Returns. exists true. now split.
    - apply Returns. exists false. now split. }
  intros b (g&U&->).
  eapply reads_bind;[exact Halt|]. intros h V.
  rewrite (proj1 (cover_exact _ _ _) (Cover g h U V)).
  apply Returns. exact F.
Qed.
Lemma context_sized size rs d p : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun tsi =>
       TranslationStartInfo_va tsi = p /\ TranslationStartInfo_size tsi = size /\
       TranslationStartInfo_accdesc tsi = d /\ TranslationStartInfo_regime tsi = Regime_EL10)
    (AArch64_GetTranslationStartInfo Regime_EL10 (AccessDescriptor_ss d) d p size).
Proof.
  intros U L F.
  unfold AArch64_GetTranslationStartInfo,undefined_TGx,AArch64_GetS1TLBContext.
  eapply reads_bind; [apply pick_present|]. intros tg _.
  eapply reads_bind with (P:=fun _ => True).
  - eapply reads_bind; [apply any_tlb|]. intros ? _.
    eapply reads_bind; [apply context_el10;assumption|].
    intros t _. apply Returns. exact I.
  - intros ? _. apply Returns. repeat split.
Qed.
Print Assumptions context_sized.
Lemma translate_any_size size {op : MemOp} rs p d :
  walk_for op rs p d ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d size) ->
  stage (returned_address rs p) rs (AArch64_TranslateAddress p d true size)
    (cons (Name InGuardedPage) nil).
Proof.
  intros W Debug. pose proof W as (_&(U&L&Tr&I)&_&(((G&E&_)&_)&_)&_).
  assert (Next:route_ready (clear_guard rs)).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard.
    simplify_regs. exact (proj1 (proj2 W)). }
  destruct Next as (_&(RME&_)&_&Idle).
  unfold AArch64_TranslateAddress. apply Inspect. rewrite I,E.
  eapply stage_bind; [exact (regime _ U L)|]. intros r ->.
  eapply stage_bind; [exact (context_sized size rs d p U L Tr)|]. intros tsi _.
  rewrite start_notice.
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
    [exact (full_address op _ _ _ W)|].
  intros s rest (->&addr&A&->).
  match goal with |- stage _ _ (_ >>= ?k) _ =>
    change (stage (returned_address rs p) (clear_guard rs) (k addr) nil) end.
  rewrite G,(proj1 A).
  eapply stage_bind with (P:=good_address p).
  { eapply reads_bind;[exact Debug|]. intros f (F&_). apply Returns. now apply good_update. }
  intros a H.
  eapply stage_bind with (P:=fun b => b = false).
  { apply Lookup. rewrite RME. apply Returns. reflexivity. }
  intros b ->. eapply stage_bind with (P:=fun x => x = a);[apply Returns; reflexivity|]. intros x ->. rewrite (proj1 H).
  apply Inspect. rewrite Idle,zero_extend_64,finish_notice.
  apply Stop. split;[reflexivity|]. destruct H as (No&V&P).
  unfold returned_address. eexists. split;[|reflexivity].
  destruct a. unfold good_address. repeat split; try assumption; reflexivity.
Qed.
Print Assumptions clean_any_size.
Print Assumptions translate_any_size.
