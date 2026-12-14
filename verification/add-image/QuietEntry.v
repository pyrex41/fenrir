(* Relate the quiet argument summary to a concrete wrapper memory. *)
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
Require Import WrapperPair.
Require Import Process EntryFacts QuietMemory.
Definition quiet_entry x y ram rs :=
  entry_facts x y ram rs /\ log_level ram = 0 /\
  Process.parse_quiet (Process.arguments x y) =
    Some (log_level ram, DiagnosticBytes.bytes ram (cmd (sample_layout x y)) 129).

Theorem quiet_initialized x y : I64 x -> I64 y ->
  quiet_entry x y (set_level (wrapper_ram x y) 0) wrapper_registers.
Proof.
  intros X Y.
  destruct (level_preserves x y _ 0 (wrapper_info x y) (wrapper_request x y X Y)
    (wrapper_strings x y)) as (Info&Bytes&Str).
  split.
  - destruct wrapper_initialized as (R&E&S&P&B).
    exact (conj R (conj E (conj S (conj P (conj B (conj Info (conj Bytes Str))))))).
  - rewrite level_readback. split;[reflexivity|].
    unfold request_buffer in Bytes. rewrite Bytes. apply Process.parse_request.
Qed.
Print Assumptions quiet_initialized.

Lemma default_rejected x y : ~ quiet_entry x y (wrapper_ram x y) wrapper_registers.
Proof. intros (_&H&_). rewrite initial_level in H. discriminate. Qed.
Print Assumptions default_rejected.

Theorem quiet_pairs write x y ram rs :
  Application.full_write write -> I64 x -> I64 y -> quiet_entry x y ram rs ->
  log_level (link_ram ram) = 0 /\
  wrapper_continues (checked_command_result write x y) x y ram rs.
Proof.
  intros W X Y (Facts&Level&_).
  split;[now rewrite saved_level|exact (any_entry_pair write x y ram rs W X Y Facts)].
Qed.
Print Assumptions quiet_pairs.
