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
Require Import CallerCompletion ExitProjection.
Definition quiet_wrapper code ram rs :=
  fetched rs (wrapper_word 47) /\
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    let initial := mark_pair 628 z in
    let op := __DecodeA64 (uint (register_lookup _PC z)) (wrapper_word 47) in
    stage (fun s m => caller_read ram runtime_link initial s m /\ returns_quiet code s)
      (reset z) op (cons (Name SEE) nil) /\
    sexec (reset z) op (caller_loaded initial runtime_link) tt.

Theorem quiet_wrapper_ready code ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = caller_slot -> register_lookup _PC rs = Ox"0000000000102AB4" ->
  register_lookup R0 rs = code -> load 8 ram (uint caller_slot) = uint runtime_link ->
  uint code = 0 \/ uint code = 1 -> quiet_wrapper code ram rs.
Proof.
  intros R E S P C Link Range.
  destruct (wrapper_completion code ram rs R E S P C Link) as (Fetch&Run&All).
  split;[exact Fetch|]. split;[exact Run|]. intros z H.
  destruct (All z H) as (Path&Exec).
  split;[|exact Exec]. eapply refine_stage;[exact Path|].
  intros t m (Read&Finish). split;[exact Read|exact (quiet_continuation code t Finish Range)].
Qed.
Print Assumptions quiet_wrapper_ready.
