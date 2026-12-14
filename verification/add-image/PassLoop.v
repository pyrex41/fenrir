(* Carry all allowed replies through the compiled byte register update. *)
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
Definition digit_iteration ram n :=
  ((digit_path ram ++ [decrease_3]) ++ [repeat_at 14 (negb (Nat.eqb n 0))])%list.

Theorem iteration_progress x y ram base result rest prev pairs n rs :
  (base <= 64)%nat -> (n < 64)%nat -> request_buffer x y ram ->
  digit_invariant x y base result rest prev pairs (S n) rs ->
  progresses regstate (digit_iteration ram n)
    (digit_invariant x y base result rest prev pairs n) rs.
Proof.
  intros Base N Buffer Inv. unfold digit_iteration.
  eapply segment_bind;[exact (prefix_pass x y ram base result rest prev pairs n rs Base N Buffer Inv)|].
  intros t (State&P&Z).
  pose proof (proj1 State) as R. pose proof (proj1 (proj2 State)) as E.
  assert (Flag: ProcState_Z (register_lookup PSTATE t) = loop_flag (negb (Nat.eqb n 0))).
  { rewrite Z. destruct (Nat.eqb n 0);reflexivity. }
  eapply segment_step;[intro u;exact (repeat_run_digit t u _ R E P Flag)|].
  cbn [progresses]. unfold digit_invariant.
  destruct (Nat.eqb n 0); unfold after_repeat,pc_after,loop_result,reset,clear_branch;
    cbn [negb]; simplify_regs; cbv beta iota zeta; try unfold pc_next; split.
  - unfold prefix_state. split;[preserve_ready;exact R|].
    unfold sp. simplify_regs. exact (proj2 State).
  - simplify_regs. rewrite P. reflexivity.
  - unfold prefix_state. split;[preserve_ready;exact R|].
    unfold sp. simplify_regs. exact (proj2 State).
  - simplify_regs. reflexivity.
Qed.
Print Assumptions iteration_progress.
