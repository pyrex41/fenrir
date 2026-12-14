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
Definition fetch_end ram rs last :=
  fetched rs (wrapper_word 17) /\ exists z t,
    sexec rs (write_reg __BranchTaken false) z tt /\
    byte_run ram (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 17)) t tt /\
    increment t last.

Lemma end_run x y ram rs last :
  both_read x y rs -> request_buffer x y ram ->
  (fetch_end ram rs last <-> last = after_digit x y rs 128).
Proof.
  intros (R&E&S0&X&Y&B&N&P&F) In.
  unfold fetch_end. rewrite end_load_same in F |- *.
  assert (L:(128 <= 128)%nat) by lia.
  set (i:=128%nat) in *.
  assert (K:forall t, byte_run ram (reset (clear_branch rs))
    (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 7)) t tt <->
    t = digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)).
  { intro t. apply digit_run;try assumption;unfold clear_branch.
    - preserve_ready. exact R.
    - simplify_regs. exact B. }
  assert (A: increment (digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)) last
           <-> last = after_digit x y rs i).
  { rewrite move_pc;unfold after_digit,pc_after,digit_final,clear_guard,mark_pair,reset,clear_branch;
    simplify_regs;[reflexivity|exact E]. }
  split.
  - intros (_&z&t&Clear&Run&End). apply clear_step in Clear. subst z.
    apply K in Run. subst t. now apply A.
  - intro Last. split;[exact F|].
    exists (clear_branch rs),(digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)).
    split;[apply clear_step;reflexivity|]. split;[apply K;reflexivity|now apply A].
Qed.
Print Assumptions end_run.

Lemma terminator_zero x y : uint (request_octet x y 128) = 0.
Proof.
  rewrite request_octet_value. unfold request,bits.
  do 2 rewrite List.app_nth2 by (rewrite encode_length;try rewrite encode_length;lia).
  rewrite !encode_length. reflexivity.
Qed.
Print Assumptions terminator_zero.
