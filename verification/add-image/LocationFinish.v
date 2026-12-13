(* Read the source pointer saved by the reporter. *)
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
Definition source_pointer := SailJoin.word Image.message.
Definition source_loaded rs := register_set R0 source_pointer (clear_guard rs).
Definition source_trace rs :=
  List.app (read_trace (source_address rs) source_pointer)
    (cons (RegisterChange (Name R0)) nil).

Theorem finish_source rs ram d :
  ready_at rs -> plain_gpr MemOp_LOAD d -> uint (source_address rs) = Image.slot ->
  load 8 ram Image.slot = Image.message ->
  reload ram d (source_loaded rs) tt rs (read_source (source_address rs) d)
    (source_trace rs).
Proof.
  intros R D E B.
  destruct (valid_fields _ (proj1 (ready_clear _ R))) as (_&_&(_&_&F)&_).
  unfold source_trace,read_source,bind0,autocast_m.
  eapply reload_resume4 with (s:=clear_guard rs) (v:=source_pointer).
  - eapply reload_bind with (es:=read_trace (source_address rs) source_pointer) (suffix:=nil).
    + exact (read_saved_location _ _ _ _ R D E B).
    + apply DoneLoad.
  - apply ChangeLoad. apply InspectLoad. simplify_regs. rewrite F.
    apply DoneLoad.
Qed.
Print Assumptions finish_source.
