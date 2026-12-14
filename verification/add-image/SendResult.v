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
Definition result_request z (s:format_state) :=
  let '(rs,ram) := s in
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup R30 rs = Ox"0000000000102A78" /\
  uint (sp rs) = result_base /\ requested_bytes ram rs = Request.bits z /\
  (forall write, Application.full_write write -> payload_sent write ram rs (Request.bits z)) /\
  (forall write next out n chunk, console_reply write ram rs next out n chunk ->
    n < 64 -> chunk <> Request.bits z).

Definition send_result := List.map (keep_second regstate memory)
  (result_call_path ++ [call_write])%list.

Theorem buffer_request initial z s :
  buffer_ready initial z s ->
  progresses format_state send_result (result_request z) s.
Proof.
  destruct s as [rs ram]. intros (R&E&P&B&_&Bytes&_).
  assert (D:direct rs) by exact (proj1 (proj1 R)).
  assert (S:sp0 rs) by (destruct R as ((_&(S&_)&_)&_);exact S).
  unfold send_result. rewrite List.map_app.
  eapply segment_bind;[exact (lift_progress _ _ _ _ _ ram (result_call_progress rs S D P E))|].
  intros [c m] [Eq Mem]. cbn [fst snd] in Eq,Mem. subst c m.
  assert (Payload:payload_ready ram (Request.bits z) (result_console_entry rs)).
  { split.
    - unfold result_console_entry,result_sized,result_pointer,pc_next,result_console_state,
        result_reg,marked,reset,clear_branch. preserve_ready. exact R.
    - expand_result. split;[reflexivity|]. split;[exact E|exact Bytes]. }
  assert (Len:List.length (Request.bits z) = 64%nat) by apply Request.encode_length.
  destruct (send_payload _ _ _ Payload ltac:(lia)) as ((v&Run)&All).
  split;[exists (v,ram);now split|].
  intros [t out] [Step Same]. cbn [fst snd] in Step,Same. subst out.
  destruct (All t Step) as ((Ready&_&_&_&_&_&Link&Stack)&Eq&Enc&Full&Short).
  cbn [progresses result_request]. split;[exact Ready|]. split;[exact Enc|].
  rewrite Link,Stack. split;[expand_result;reflexivity|].
  split;[unfold sp;expand_result;exact B|]. rewrite Len in Short.
  exact (conj Eq (conj Full Short)).
Qed.
Print Assumptions buffer_request.

Theorem parsed_request x y ram rs :
  I64 x -> I64 y -> I64 (x+y) -> command_ready rs -> request_buffer x y ram ->
  progresses format_state (success_buffer_path ram ++ send_result)%list
    (result_request (x+y)) (rs,ram).
Proof.
  intros X Y S R B.
  eapply segment_bind;[exact (parsed_buffer x y ram rs X Y S R B)|].
  intros t T. exact (buffer_request _ _ _ T).
Qed.
Print Assumptions parsed_request.
