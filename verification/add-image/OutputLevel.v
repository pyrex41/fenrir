(* Both output paths preserve the four bytes read by the quiet exit. *)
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
Lemma buffer_level initial z s : buffer_ready initial z s ->
  log_level (snd s) = log_level initial.
Proof.
  destruct s as [rs ram]. intros (_&_&_&_&_&_&Outside).
  apply load_preserved_range. intros q Q. apply Outside.
  left. unfold log_cell in Q. change (q < 0x13ffb0). lia.
Qed.
Print Assumptions buffer_level.

Lemma diagnostic_level x y write ram rs s m :
  through_output write (sample_layout x y) ram rs s m ->
  let t := mark_pair 616 rs in
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    log_level after = log_level ram.
Proof.
  intros ((C&_)&_) t target U after.
  destruct C as (C&_).
  destruct (proj2 (proj1 (proj1 (proj1 (proj1 (proj1 C))))) target U) as (_&_&_&_&Other&_).
  apply load_preserved_range. intros q Q. unfold log_cell in Q.
  apply Other;left;[change (q < 0x13ffe0)|unfold Image.slot];lia.
Qed.
Print Assumptions diagnostic_level.

Definition level_sum write z (s:format_state) :=
  let '(rs,ram) := s in
  sum_completion write z (rs,ram) /\
  forall last out n chunk, written write ram rs last out n chunk -> log_level out = 0.

Theorem parsed_level_sum write x y ram rs :
  Application.full_write write -> I64 x -> I64 y -> I64 (x+y) ->
  command_ready rs -> request_buffer x y ram ->
  load 8 ram (uint caller_slot) = uint runtime_link -> log_level ram = 0 ->
  progresses format_state (success_buffer_path ram ++ send_result)%list
    (level_sum write (x+y)) (rs,ram).
Proof.
  intros W X Y Sum R B Link Level.
  eapply segment_bind;[exact (parsed_buffer x y ram rs X Y Sum R B)|].
  intros s T. pose proof (request_frame _ _ _ T) as H. unfold send_result in H.
  eapply segment_map;[exact (retain_second _ _ _ _ _ H)|].
  intros [t mem] (Req&Frame).
  pose proof (result_delivery write (x+y) (t,mem) W (proj1 Req)) as D.
  split;[exact (complete_sum write (x+y) ram (t,mem) Link (conj D Req))|].
  intros last out n chunk Written.
  destruct (proj2 D last out n chunk Written) as (_&_&_&_&_&Mem&_).
  change (mem = snd s) in Frame. rewrite Mem,Frame,(buffer_level _ _ _ T). exact Level.
Qed.
Print Assumptions parsed_level_sum.
