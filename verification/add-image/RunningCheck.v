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
Require Import TranslateChecked FullAddressProof SampleWalks SailGuardDelta
  SailPostState SailSequential SailBacking.
Require Import CleanCover SamplePair.
Require Import CleanModel.
Require Import RunningFields.

Lemma no_lock rs : running_fields rs -> reads rs (fun b => b = false) (DoubleLockStatus tt).
Proof.
  intros (_&_&_&_&_&F).
  unfold DoubleLockStatus. eapply reads_bind with (P:=fun b => b = false).
  - apply Lookup. rewrite F. apply Returns. reflexivity.
  - intros b ->. apply Returns. reflexivity.
Qed.

Lemma no_halt rs : route_ready rs -> running_fields rs ->
  reads rs (fun b => b = false) (HaltOnBreakpointOrWatchpoint tt).
Proof.
  intros (U&L&T&_) A. pose proof A as (E&M&_).
  unfold HaltOnBreakpointOrWatchpoint,and_boolM.
  eapply reads_bind with (P:=fun b => b = false).
  { eapply reads_bind with (P:=fun _ => True).
    { unfold HaltingAllowed,or_boolM.
      eapply reads_bind with (P:=fun b => b = false).
      { eapply reads_bind;[exact (running_status _ A)|]. intros b ->. exact (no_lock _ A). }
      intros b ->. eapply reads_bind;[exact (current_label _ U L T)|].
      intros ss ->. apply Lookup.
      destruct (register_lookup DBGEN rs); try apply Lookup; apply Returns; exact I. }
    intros b _. destruct b;[|apply Returns;reflexivity].
    apply Lookup. apply Lookup. rewrite E,M. apply Returns. vm_compute. reflexivity. }
  intros b ->. apply Returns. reflexivity.
Qed.
Print Assumptions no_halt.
