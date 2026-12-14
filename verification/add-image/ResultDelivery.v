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
Require Import ResultWords ResultSteps ResultCallPath SendPayload ParsedBuffer.
Require Import SendResult WrapperReturn ResultFrame.
Lemma sum_after_reply write ram rs next out n chunk :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R30 rs = destination_pc SumOutput ->
  console_reply write ram rs next out n chunk ->
  (exists last, console_return next last) /\
  forall last, console_return next last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = destination_pc SumOutput /\
    sint (register_lookup R0 last) = n /\ sp last = sp rs.
Proof.
  intros R E L H. pose proof (reply_exact _ _ _ _ _ _ _ H) as (_&_&Count&_).
  destruct H as [n Fetch PC Num Fd W I Bound].
  assert (A:ready_at (reply_state rs n)).
  { unfold reply_state,pc_next. preserve_ready. exact R. }
  assert (K:forall last, console_return (reply_state rs n) last <->
    last = sum_back (clear_branch (reply_state rs n))).
  { intro last. apply (return_to_wrapper SumOutput); [exact (proj1 (proj1 A))| | |];
      unfold reply_state,pc_next; simplify_regs; [exact L|rewrite PC; reflexivity|exact E]. }
  split;[eexists;apply K;reflexivity|].
  intros last End. apply K in End. subst last. split.
  - unfold sum_back,reset,clear_branch. preserve_ready. exact A.
  - unfold sum_back,reset,clear_branch,sp. simplify_regs.
    split;[unfold reply_state,pc_next;simplify_regs;exact E|].
    split;[reflexivity|]. split;[exact Count|].
    unfold reply_state,pc_next. simplify_regs. reflexivity.
Qed.
Print Assumptions sum_after_reply.

Definition delivered_sum write z (s:format_state) :=
  let '(rs,ram) := s in
  (exists last, written write ram rs last ram 64 (Request.bits z)) /\
  forall last out n chunk, written write ram rs last out n chunk ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = destination_pc SumOutput /\
    sint (register_lookup R0 last) = 64 /\ uint (sp last) = result_base /\
    out = ram /\ n = 64 /\ chunk = Request.bits z.

Lemma result_delivery write z s :
  Application.full_write write -> result_request z s -> delivered_sum write z s.
Proof.
  destruct s as [rs ram]. intros W (R&E&L&B&_&Full&_).
  specialize (Full write W). unfold payload_sent in Full.
  assert (Len:List.length (Request.bits z) = 64%nat) by apply Request.encode_length.
  rewrite Len in Full. destruct Full as ((next&Reply)&All).
  split.
  - destruct (proj1 (sum_after_reply _ _ _ _ _ _ _ R E L Reply)) as (last&End).
    exists last,next. now split.
  - intros last out n chunk (t&H&End).
    destruct (All _ _ _ _ H) as (_&Mem&N&Data).
    destruct (proj2 (sum_after_reply _ _ _ _ _ _ _ R E L H) last End)
      as (Ready&Code&PC&Count&Stack).
    rewrite Count,Stack,B,N,Data,Mem.
    split;[exact Ready|]. split;[exact Code|]. split;[exact PC|]. repeat split.
Qed.
Print Assumptions result_delivery.

Theorem parsed_delivery write x y ram rs :
  Application.full_write write -> I64 x -> I64 y -> I64 (x+y) ->
  command_ready rs -> request_buffer x y ram ->
  progresses format_state (success_buffer_path ram ++ send_result)%list
    (fun s => delivered_sum write (x+y) s /\ caller_preserved ram (x+y) s) (rs,ram).
Proof.
  intros W X Y S R B.
  eapply segment_bind;[exact (parsed_buffer x y ram rs X Y S R B)|].
  intros s T. eapply segment_map;[exact (request_frame _ _ _ T)|].
  intros t H. split;[exact (result_delivery write (x+y) t W (proj1 H))|exact H].
Qed.
Print Assumptions parsed_delivery.
