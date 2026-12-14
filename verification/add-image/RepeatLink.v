(* Carry all allowed replies through the compiled byte register update. *)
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
Require Import LocationFinish LocationWord LocateAfterPrefix.

Require Import LocationDecode.

Require Import ScanEntry ScanStart.

Require Import ScanPath ScanValues ScanRead ScanIndex.

Require Import ScanInputs ScanStage ScanReceive.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ScanDecode ScanReply.

Require Import ScanFinish ScanRun.

Require Import DigitDecode DigitRead DigitWindow DigitStage DigitFinish EntryBuffer ScanResult.
Require Import InputAdvance DigitResult DigitBounds CounterReady CounterPath InputRead Segment SegmentBind CallerRead.
Require Import DigitFields BitStep.
Require Import ReadyFlags BitFields BitFlags BitBranch BitDecision.
Require Import CompareRoute.

Require Import ToAccumulator AppendStep AppendMath ParserGap.
Require Import AppendFields CursorStep.
Require Import CursorFields.
Require Import RepeatStep.
Definition repeat_at i again := fragment (ranged (loop_writes again)) (wrapper_word i).
Definition after_repeat target again rs := pc_after (loop_result target again (clear_branch rs)).
Lemma repeat_run_digit rs t again :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A30" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  (repeat_at 14 again rs t <-> t = after_repeat (Ox"0000000000102A14") again rs).
Proof.
  intros R E P Z. pose proof (proj1 (proj1 (proj2 R))) as U.
  unfold repeat_at,after_repeat. apply fragment_step.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply repeat_digit_safe; unfold user_branch,clear_branch in *; simplify_regs; assumption.
  - intros pc s. apply repeat_digit_step; unfold user_branch,clear_branch in *; simplify_regs; assumption.
  - destruct again; unfold loop_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions repeat_run_digit.
Lemma repeat_run_operand rs t again :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A38" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  (repeat_at 16 again rs t <-> t = after_repeat (Ox"0000000000102A08") again rs).
Proof.
  intros R E P Z. pose proof (proj1 (proj1 (proj2 R))) as U.
  unfold repeat_at,after_repeat. apply fragment_step.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply repeat_operand_safe; unfold user_branch,clear_branch in *; simplify_regs; assumption.
  - intros pc s. apply repeat_operand_step; unfold user_branch,clear_branch in *; simplify_regs; assumption.
  - destruct again; unfold loop_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions repeat_run_operand.
