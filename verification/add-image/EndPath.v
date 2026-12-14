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
Require Import PassLoop.
Require Import OuterCount ReadOperand PairBranch.
Require Import ParsePair.
Require Import EndWords SignedPair.
Require Import EndLoad EndTest.
Definition check_end := fragment (ranged [Name SEE]%list) (wrapper_word 18).
Definition before_add rs := pc_next (register_set SEE 117 (reset (clear_branch rs))).
Definition call_ready x y rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  sint (register_lookup R1 rs) = x /\ sint (register_lookup R0 rs) = y /\
  register_lookup _PC rs = Ox"0000000000102A44" /\ fetched rs (wrapper_word 19).

Lemma check_end_run rs last :
  user_branch rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A40" -> uint (register_lookup R4 rs) = 0 ->
  (check_end rs last <-> last = before_add rs).
Proof.
  intros U E P V.
  assert (Z:register_lookup R4 rs = Ox"0000000000000000")
    by (apply bv_eq;rewrite <- word_unsigned;exact V).
  unfold check_end,before_add.
  rewrite (fragment_step _ _ _ _ (register_set SEE 117 (reset (clear_branch rs)))).
  - unfold pc_after,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply end_safe;unfold user_branch,clear_branch in *;simplify_regs;assumption.
  - intros pc t. apply end_step;unfold user_branch,clear_branch in *;simplify_regs;assumption.
  - unfold reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions check_end_run.

Definition parse_checked ram := (parse_pair ram ++ [fetch_end ram;check_end])%list.
Theorem checked_request x y ram rs :
  I64 x -> I64 y -> command_ready rs -> request_buffer x y ram ->
  progresses regstate (parse_checked ram) (call_ready x y) rs.
Proof.
  intros X Y Ready Buffer. unfold parse_checked.
  eapply segment_bind;[exact (compiled_operands x y ram rs X Y Ready Buffer)|].
  intros t (Read&A&B).
  eapply segment_step;[intro u;exact (end_run x y ram t u Read Buffer)|].
  destruct Read as (R&E&S0&_&_&_&_&P&F).
  eapply segment_step with (result:=before_add (after_digit x y t 128)).
  - intro u. apply check_end_run;unfold after_digit,pc_next,digit_final,clear_guard,mark_pair,reset,clear_branch.
    + unfold user_branch. simplify_regs. exact (proj1 (proj1 (proj2 R))).
    + simplify_regs. exact E.
    + simplify_regs. rewrite P. reflexivity.
    + simplify_regs. rewrite widened_value. apply terminator_zero.
  - cbn [progresses]. unfold call_ready,before_add,after_digit,pc_next,digit_final,clear_guard,mark_pair,reset,clear_branch.
    split;[preserve_ready;exact R|]. unfold sp,fetched. simplify_regs. rewrite P.
    split;[exact E|]. split;[exact S0|]. split;[exact A|]. split;[exact B|].
    split;[reflexivity|vm_compute;reflexivity].
Qed.
Print Assumptions checked_request.
