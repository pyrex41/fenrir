(* Wrapper return proof. CallerDecode handles the saved link at the wrapper stack pointer. *)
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
Require Import CallerWord CallerFinish.
Lemma caller_transfer pc :
  __DecodeA64 pc (wrapper_word 47) = SEE_guard 628 restore_caller.
Proof. rewrite load_caller. reflexivity. Qed.

Definition caller_read ram v initial s m :=
  caller_result initial s m /\ forall d, plain_gpr MemOp_LOAD d ->
    m = read_caller (sp s) d ->
    reload ram d (caller_loaded s v) tt s m (caller_trace s v).

Theorem decode_caller rs pc ram (link:mword 64) :
  ready_at rs -> sp rs = caller_slot ->
  load 8 ram (uint caller_slot) = uint link ->
  stage (caller_read ram link (mark_pair 628 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 47)) (cons (Name SEE) nil).
Proof.
  intros R Stack Bytes. rewrite caller_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 628 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (P:sp t = caller_slot) by (unfold t,sp,mark_pair,reset;simplify_regs;exact Stack).
  destruct (proj1 Ready) as (D&S&L&_).
  assert (Inputs:inputs_ok t).
  { apply prepare_pair;[exact D|exact S|rewrite P;vm_compute;reflexivity]. }
  eapply refine_stage;[apply serve_caller;[exact (proj1 D)|exact L|exact Inputs|]|].
  - apply can_load;[exact (access_ready _ D S)|]. change (IsAligned__1 (sp t) 8 = true). rewrite P. vm_compute. reflexivity.
  - intros s m H. split;[exact H|]. intros d A Eq. rewrite Eq.
    destruct H as (->&_). exact (finish_caller _ _ _ _ Ready A P Bytes).
Qed.
Print Assumptions caller_transfer.
Print Assumptions decode_caller.
