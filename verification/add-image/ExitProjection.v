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
Require Import RunningFields RunningProfile.
Require Import TotalEffects CheckedWitness.
Require Import TotalWord DerivedPair ReachedPair.
Require Import TotalPair PlainSave.
Require Import TotalSample TraceBytes.
Require Import SaveToSite SailRange SailWalkFull SailStore.
Require Import SiteReady SiteDecode SiteWrite.
Require Import SiteExecution SiteWalk.
Require Import SailGuarded SailReturnSafe.
Require Import HelperReturn.
Require Import HelperBytes PlainLoad SampleReload Reload ReloadPair.
Require Import DecodedReload.
Require Import ReporterReturn DiagnosticBytes Loaded.
Require Import WrapperSelect AfterReport.
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Require Import PrefixOutput ConsoleWords ConsoleMoves ConsoleJump ConsoleRoute WriteNumber.
Require Import WriteRequest.
Require Import HostReply ConsoleReturn.
Require Import PrefixRequest HostReturn.

Require Import LocationPage PrefixDelivered.

Require Import ReadWord SailReceive.

Require Import LocationRead LocationStage.
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import CallerDecode RuntimeReturn OverflowStatus SiteDelivery.
Require Import ReturnStatus.

Require Import QuietScratch.
Require Exit.
Definition exit_projection rs :=
  Exit.Spt (uint (register_lookup _PC rs)) (uint (sp rs) - 0x140000)
    (uint (register_lookup R0 rs)) (uint (register_lookup R8 rs))
    (uint (register_lookup R9 rs)) (uint (register_lookup R19 rs))
    (uint (register_lookup R30 rs))
    (eq_vec (ProcState_C (register_lookup PSTATE rs)) ('b"1")) nil.

Lemma exit_from_status code rs :
  status_is code rs -> uint code = 0 \/ uint code = 1 ->
  observe_exit (exit_projection rs) = Some (0x1029c4,94,uint code,-48,true).
Proof.
  intros (PC&Status&Stack) Range. unfold exit_projection.
  rewrite PC,Status,Stack. apply quiet_scratch. exact Range.
Qed.
Print Assumptions exit_from_status.

Definition returns_quiet code s :=
  let loaded := caller_loaded s runtime_link in
  (exists u, increment loaded u) /\ forall u, increment loaded u ->
    (exists last, runtime_return u last) /\ forall last, runtime_return u last ->
      status_is code last /\ observe_exit (exit_projection last) =
        Some (0x1029c4,94,uint code,-48,true).

Lemma quiet_continuation code s :
  returns_status code s -> uint code = 0 \/ uint code = 1 -> returns_quiet code s.
Proof.
  intros (Run&All) Range. split;[exact Run|].
  intros u Step. destruct (All u Step) as (End&Post). split;[exact End|].
  intros last H. split;[exact (Post last H)|exact (exit_from_status code last (Post last H) Range)].
Qed.
Print Assumptions quiet_continuation.
