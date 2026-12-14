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
Require Import ResultDelivery ReleasePath ReleaseSteps ReleaseWords ClearValue RecoverSlot.
Require Import RuntimeReturn ReturnStatus CallerCompletion QuietWrapper.

Definition zero_exit ram := quiet_wrapper (Ox"0000000000000000") ram.
Lemma release_to_zero ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = destination_pc SumOutput ->
  uint (sp rs) = result_base ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses regstate release_path (zero_exit ram) rs.
Proof.
  intros R E P B Link.
  assert (S:sp0 rs) by (destruct R as ((_&(S&_)&_)&_);exact S).
  eapply segment_map;[exact (release_progress rs S (proj1 (proj1 (proj2 R))) P E)|].
  intros t ->. apply quiet_wrapper_ready.
  - unfold at_exit,after_zero,after_release,pc_next,to_exit,released,set_ClearValue,reset,clear_branch.
    preserve_ready. exact R.
  - expand_release. exact E.
  - unfold sp. expand_release. apply recover_caller_slot. exact B.
  - expand_release. reflexivity.
  - expand_release. reflexivity.
  - exact Link.
  - left. reflexivity.
Qed.
Print Assumptions release_to_zero.

Definition sum_completion write z (s:format_state) :=
  let '(rs,ram) := s in
  delivered_sum write z (rs,ram) /\
  forall last out n chunk, written write ram rs last out n chunk ->
    progresses regstate release_path (zero_exit out) last.

Lemma complete_sum write z initial s :
  load 8 initial (uint caller_slot) = uint runtime_link ->
  delivered_sum write z s /\ caller_preserved initial z s ->
  sum_completion write z s.
Proof.
  destruct s as [rs ram]. intros Link (Delivered&_&Frame).
  split;[exact Delivered|]. intros last out n chunk W.
  destruct (proj2 Delivered last out n chunk W) as (R&E&P&_&B&Mem&_).
  apply release_to_zero;try assumption. subst out.
  exact (eq_trans (Frame 8%nat) Link).
Qed.
Print Assumptions complete_sum.

Theorem parsed_success_exit write x y ram rs :
  Application.full_write write -> I64 x -> I64 y -> I64 (x+y) ->
  command_ready rs -> request_buffer x y ram ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses format_state (success_buffer_path ram ++ send_result)%list
    (sum_completion write (x+y)) (rs,ram).
Proof.
  intros W X Y S R B Link.
  eapply segment_map;[exact (parsed_delivery write x y ram rs W X Y S R B)|].
  intros t H. exact (complete_sum write (x+y) ram t Link H).
Qed.
Print Assumptions parsed_success_exit.
