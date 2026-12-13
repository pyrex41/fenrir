(* Wrapper return proof. CallerFinish handles the saved link at the wrapper stack pointer. *)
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
Definition caller_loaded rs (v:mword 64) :=
  register_set SP_EL0 (up (sp rs)) (register_set R30 v (clear_guard rs)).
Definition caller_trace rs v :=
  List.app (read_trace (sp rs) v)
    (cons (RegisterChange (Name R30)) (cons (RegisterChange (Name SP_EL0)) nil)).

Theorem finish_caller rs ram d (v:mword 64) :
  ready_at rs -> plain_gpr MemOp_LOAD d -> sp rs = caller_slot ->
  load 8 ram (uint caller_slot) = uint v ->
  reload ram d (caller_loaded rs v) tt rs (read_caller (sp rs) d)
    (caller_trace rs v).
Proof.
  intros R D E B.
  destruct (valid_fields _ (proj1 (ready_clear _ R))) as (S&_&(_&_&F)&_).
  unfold caller_trace,read_caller,bind0,autocast_m.
  eapply reload_resume4 with (s:=clear_guard rs) (v:=v).
  - eapply reload_bind with (es:=read_trace (sp rs) v) (suffix:=nil).
    + exact (read_caller_slot _ _ _ _ R D E B).
    + apply DoneLoad.
  - apply ChangeLoad. apply InspectLoad. simplify_regs. unfold sp0 in S. rewrite S.
    apply ChangeLoad. apply InspectLoad. simplify_regs. rewrite F.
    unfold caller_loaded,up. repeat rewrite zero_extend_64. apply DoneLoad.
Qed.
Print Assumptions finish_caller.
