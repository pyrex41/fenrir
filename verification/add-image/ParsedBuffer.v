(* From the arithmetic return to the first formatter instruction. *)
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
Definition to_formatter ram :=
  ((enter_add ram ++ [normal_path]) ++ prepare_buffer)%list.
Definition success_buffer_path ram :=
  (List.map (keep_second regstate memory) (to_formatter ram) ++ format_loop)%list.

Theorem to_formatter_progress x y ram rs :
  I64 x -> I64 y -> I64 (x+y) -> command_ready rs -> request_buffer x y ram ->
  progresses regstate (to_formatter ram) (format_entry (x+y)) rs.
Proof.
  intros X Y S R B. unfold to_formatter.
  eapply segment_bind;[exact (parsed_ready x y ram rs X Y S R B)|].
  intros t H. exact (prepare_sum x y t H).
Qed.
Print Assumptions to_formatter_progress.

Theorem parsed_buffer x y ram rs :
  I64 x -> I64 y -> I64 (x+y) -> command_ready rs -> request_buffer x y ram ->
  progresses format_state (success_buffer_path ram) (buffer_ready ram (x+y)) (rs,ram).
Proof.
  intros X Y S R B. unfold success_buffer_path.
  eapply segment_bind;[exact (lift_progress _ _ _ _ _ ram (to_formatter_progress x y ram rs X Y S R B))|].
  intros [t out] [Facts Eq]. cbn [fst snd] in Facts,Eq. subst out.
  destruct Facts as (Ready&Enc&PC&Base&Value&Count).
  exact (compiled_buffer t ram (x+y) Ready Enc PC Base Value Count).
Qed.
Print Assumptions parsed_buffer.
