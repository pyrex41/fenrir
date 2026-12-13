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
Require Import SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.
Require Import SailRegime SailWidth SailInitWidth SailEntryWidth SailWidthCase
  SailSaveStage SailArithmetic FrameBytes.
Require Import SailCandidate SailWalkRequest.
Require Import SailWalkSave SailBoundaries SailRam SailParameters SailStageOne SailBlankAddress.
Require Import TagIdentity SailAlignmentCheck.

Require Import SailPosted.
Require Import CheckedOutput.
Require Import FullAddressProof SailContext.

Lemma finish_notice a : end_translation a = returnM tt.
Proof. reflexivity. Qed.

Lemma good_update p a f : good_address p a -> FaultRecord_statuscode f = Fault_None ->
  good_address p {[ a with AddressDescriptor_fault := f ]}.
Proof.
  intros (_&V&P) F. destruct a. unfold good_address,IsFault. cbn. rewrite F.
  repeat split; assumption.
Qed.

Lemma translate_checked {op : MemOp} rs p d :
  walk_for op rs p d ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 8) ->
  stage (returned_address rs p) rs (AArch64_TranslateAddress p d true 8)
    (cons (Name InGuardedPage) nil).
Proof.
  intros W Debug. pose proof W as (_&(U&L&Tr&I)&_&(((G&E&_)&_)&_)&_).
  assert (Next:route_ready (clear_guard rs)).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard.
    simplify_regs. exact (proj1 (proj2 W)). }
  destruct Next as (_&(RME&_)&_&Idle).
  unfold AArch64_TranslateAddress. apply Inspect. rewrite I,E.
  eapply stage_bind; [exact (regime _ U L)|]. intros r ->.
  eapply stage_bind; [exact (context_start rs d p U L Tr)|]. intros tsi _.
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
Print Assumptions translate_checked.
