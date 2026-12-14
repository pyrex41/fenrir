(* The option handler and wrapper are separated by an explicit startup gap. *)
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
Require Import CallerBytes RetainSecond SiteDelivery QuietEntry.
Require Import OutputLevel ErrorLevel.
Require Import QuietSetter LevelPair.
Definition keeps_log (before after:memory) :=
  forall q, log_cell <= q < log_cell + 4 -> after q = before q.

Lemma setter_to_entry x y a b r initial returned ram rs :
  setup_run 5 (option_start a b r initial) = Some returned ->
  keeps_log (contents returned) ram ->
  entry_facts x y ram rs -> quiet_entry x y ram rs.
Proof.
  rewrite linked_setter. intros H Keep Facts. inversion H;subst.
  assert (Level : log_level ram = 0).
  { unfold log_level. rewrite (load_preserved_range 4 (set_level initial 0) ram log_cell Keep).
    exact (level_readback initial). }
  split;[exact Facts|]. split;[exact Level|].
  destruct Facts as (_&_&_&_&_&_&Bytes&_).
  unfold request_buffer in Bytes. rewrite Level,Bytes. apply Process.parse_request.
Qed.
Print Assumptions setter_to_entry.

Theorem after_setter write x y a b r initial returned ram rs :
  Application.full_write write -> I64 x -> I64 y ->
  setup_run 5 (option_start a b r initial) = Some returned ->
  keeps_log (contents returned) ram -> entry_facts x y ram rs ->
  wrapper_continues (level_command write x y) x y ram rs.
Proof.
  intros W X Y Step Keep Entry.
  exact (level_pair write x y ram rs W X Y
    (setter_to_entry x y a b r initial returned ram rs Step Keep Entry)).
Qed.
Print Assumptions after_setter.

Lemma setter_contract_inhabited x y a b r : I64 x -> I64 y ->
  exists returned ram rs,
    setup_run 5 (option_start a b r (wrapper_ram x y)) = Some returned /\
    keeps_log (contents returned) ram /\ entry_facts x y ram rs.
Proof.
  intros X Y. exists (option_return (set_level (wrapper_ram x y) 0)),
    (set_level (wrapper_ram x y) 0), wrapper_registers.
  split;[apply linked_setter|]. split;[intros q _;reflexivity|].
  exact (proj1 (quiet_initialized x y X Y)).
Qed.
Print Assumptions setter_contract_inhabited.
