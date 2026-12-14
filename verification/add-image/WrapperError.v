(* Both diagnostic chunks and quiet status one from the constructed call. *)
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
Lemma parsed_diagnostics x y write ram rs :
  reporter_ready rs -> strings ram -> Application.full_write write ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  report_stage rs (through_runtime write (sample_layout x y) ram rs) /\
  report_stage rs (through_error_exit write (sample_layout x y) ram rs).
Proof.
  intros R S W Link.
  pose proof (extend_branch _ _ _ (parsed_report x y ram rs R)) as Branch.
  pose proof (extend_prefix x y _ _ S Branch) as Prefix.
  pose proof (extend_request _ _ _ Prefix) as Request.
  pose proof (extend_delivery _ _ _ _ W Request) as Delivery.
  pose proof (extend_scan_entry x y _ _ _ S Delivery) as Scan.
  pose proof (extend_output _ _ _ _ W Scan) as Out.
  exact (conj (extend_runtime x y _ _ _ Link Out) (extend_error_exit x y _ _ _ Link Out)).
Qed.
Print Assumptions parsed_diagnostics.

Definition error_command x y write ram rs :=
  progresses regstate (enter_add ram ++ (cons overflow_prefix nil))%list
    (fun t => reporter_ready t /\
      report_stage t (through_runtime write (sample_layout x y) ram t) /\
      report_stage t (through_error_exit write (sample_layout x y) ram t)) rs.

Theorem wrapper_error x y write : I64 x -> I64 y -> ~ I64 (x+y) ->
  Application.full_write write ->
  wrapper_continues (error_command x y write) x y (wrapper_ram x y) wrapper_registers.
Proof.
  intros X Y Bad W. destruct wrapper_initialized as (R&E&S&P&B).
  apply continue_startup;try assumption.
  - exact (wrapper_info x y).
  - intros u Ready. unfold error_command. eapply segment_map.
    + exact (parsed_reporter_ready x y _ u X Y Bad Ready
        (proj1 (preserved_request x y _ X Y (wrapper_request x y X Y)))).
    + intros t T. split;[exact T|].
      exact (parsed_diagnostics x y write _ t T (save_keeps_strings _ (wrapper_strings x y))
        W (proj1 (saved_link_bytes _))).
Qed.
Print Assumptions wrapper_error.
