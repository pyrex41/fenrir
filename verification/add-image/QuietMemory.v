(* The quiet option updates the log cell. Startup instruction execution remains open. *)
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
Require Import Request DigitPath CountLink CountResult ParserSuffix.
Require Import ParserInvariant CountStep.
Require Import PrefixPass RepeatStep RepeatLink Countdown.
Require Import PassLoop.
Require Import OuterCount ReadOperand PairBranch.
Require Import ParsePair.
Require Import EndWords SignedPair.
Require Import EndLoad EndTest.
Require Import EndPath AddEntry.
Require Import AddLink.
Require Import ParsedSum.
Require Import SuccessReady.
Require Import ParsedReady SuccessBranch OutputAllocate OutputCount BufferSteps ResultStore.
Require Import PrepareSum SegmentLift FormatLoop BufferReady.
Require Import ResultWords ResultSteps ResultCallPath SendPayload ParsedBuffer.
Require Import SendResult WrapperReturn ResultFrame.
Require Import ResultDelivery ReleasePath ReleaseSteps ReleaseWords ClearValue RecoverSlot.
Require Import RuntimeReturn ReturnStatus CallerCompletion QuietWrapper.

Require Import StartupBind WrapperSeed WrapperRam SuccessExit EntryMemory InputPath.
Require Import ReporterReady WrapperChecked.
Require Import ParsedReport.
Require Import ReportStages ErrorCompletion OutputReturn SiteOutput.
Require Import WrapperSuccess WrapperError.
Definition log_cell : Z := 0x107068.
Definition log_level (m:memory) := load 4 m log_cell.
Definition set_level (m:memory) v := store 4 m log_cell v.
Lemma initial_level x y : log_level (wrapper_ram x y) = 2.
Proof.
  unfold log_level,wrapper_ram. rewrite load_frame.
  - unfold log_cell. cbn [load]. unfold command_region. vm_compute. reflexivity.
  - left. change (0x107068 + 4 <= 0x108000). lia.
Qed.
Print Assumptions initial_level.

Lemma level_readback m : log_level (set_level m 0) = 0.
Proof. apply readback. change (0 <= 0 < 4294967296). lia. Qed.
Print Assumptions level_readback.

Lemma level_bytes m v n p : log_cell + 4 <= p ->
  DiagnosticBytes.bytes (set_level m v) p n = DiagnosticBytes.bytes m p n.
Proof.
  revert p. induction n;intros p H;[reflexivity|].
  cbn [DiagnosticBytes.bytes]. unfold set_level in *.
  rewrite unchanged by (right;exact H). rewrite IHn by lia. reflexivity.
Qed.
Print Assumptions level_bytes.

Lemma level_preserves x y m v :
  points_to_input m -> request_buffer x y m -> strings m ->
  points_to_input (set_level m v) /\ request_buffer x y (set_level m v) /\
  strings (set_level m v).
Proof.
  intros Info Request (A&B). split.
  - unfold points_to_input,set_level. rewrite load_frame;[exact Info|].
    right. change (0x107068 + 4 <= 0x108000). lia.
  - split.
    + unfold request_buffer. rewrite level_bytes;[exact Request|].
      change (0x107068 + 4 <= 0x131000). lia.
    + split; intros q Q; unfold set_level;
        [rewrite unchanged;[apply A;exact Q|]|rewrite unchanged;[apply B;exact Q|]].
      all: left; unfold log_cell; unfold Image.message,Loaded.app,site_bytes in Q; cbn [List.length] in Q; lia.
Qed.
Print Assumptions level_preserves.

Lemma saved_level m : log_level (link_ram m) = log_level m.
Proof.
  unfold log_level,link_ram. apply load_frame. left.
  change (0x107068 + 4 <= 0x13fff0). lia.
Qed.
Print Assumptions saved_level.
