(* Bind the level in returned RAM to both modeled exit paths. *)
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
Definition level_command write x y ram rs :=
  if AddFlag.overflow_bit x y
  then progresses regstate (enter_add ram ++ (cons overflow_prefix nil))%list
    (fun t => reporter_ready t /\
      report_stage t (through_runtime write (sample_layout x y) ram t) /\
      report_stage t (through_level_exit write (sample_layout x y) ram t)) rs
  else progresses format_state (success_buffer_path ram ++ send_result)%list
    (level_sum write (x+y)) (rs,ram).

Theorem level_pair write x y ram rs :
  Application.full_write write -> I64 x -> I64 y -> quiet_entry x y ram rs ->
  wrapper_continues (level_command write x y) x y ram rs.
Proof.
  intros W X Y ((R&E&S&P&B&Info&Bytes&Str)&Level&_).
  apply continue_startup;try assumption.
  intros u Ready.
  pose proof (proj1 (preserved_request x y ram X Y Bytes)) as Request.
  pose proof (proj1 (saved_link_bytes ram)) as Link.
  pose proof (eq_trans (saved_level ram) Level) as L.
  unfold level_command.
  destruct (AddFlag.flag_correct x y X Y) as (Bad&_).
  destruct (AddFlag.overflow_bit x y) eqn:F.
  - eapply segment_map.
    + exact (parsed_reporter_ready x y _ u X Y (proj1 Bad eq_refl) Ready Request).
    + intros t T. split;[exact T|].
      destruct (parsed_diagnostics x y write _ t T (save_keeps_strings ram Str) W Link)
        as (Runtime&Exit).
      exact (conj Runtime (extend_level_exit x y _ t write L Exit)).
  - assert (Sum:I64 (x+y)).
    { assert (N:~ ~ I64 (x+y)) by (intro H; apply Bad in H; discriminate).
      unfold I64 in *. lia. }
    exact (parsed_level_sum write x y _ u W X Y Sum Ready Request Link L).
Qed.
Print Assumptions level_pair.
