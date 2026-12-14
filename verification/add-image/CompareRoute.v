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
Definition check_bit := fragment (ranged
  [Name SEE; Name PSTATE; Name PSTATE; Name PSTATE; Name PSTATE]%list) (wrapper_word 9).
Definition test_result rs :=
  pc_next (compared (register_lookup R4 (clear_branch rs)) (clear_branch rs)).
Definition check_high := fragment (ranged [Name SEE]%list) (wrapper_word 10).
Definition high_result rs := pc_next (register_set SEE 69 (reset (clear_branch rs))).

Lemma test_ready rs : ready_at rs -> ready_at (test_result rs).
Proof.
  intro R. unfold test_result,pc_next. preserve_ready.
  unfold compared.
  replace (register_lookup PSTATE (clear_branch rs)) with
    (register_lookup PSTATE (register_set SEE 21 (reset (clear_branch rs))))
    by (unfold reset; simplify_regs; reflexivity).
  apply ready_nzcv. unfold reset,clear_branch. preserve_ready. exact R.
Qed.
Print Assumptions test_ready.

Lemma test_run rs t :
  fetched rs (wrapper_word 9) -> register_lookup __ThisInstrEnc rs = __A64 ->
  (check_bit rs t <-> t = test_result rs).
Proof.
  intros F E. unfold check_bit,test_result.
  rewrite (fragment_step _ _ _ _
    (compared (register_lookup R4 (clear_branch rs)) (clear_branch rs))).
  - unfold pc_after,compared,reset,clear_branch. simplify_regs. reflexivity.
  - exact F.
  - intro pc. apply compare_safe.
  - intros pc s. apply compare_step.
  - unfold compared,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions test_run.

Lemma high_run rs t :
  fetched rs (wrapper_word 10) -> register_lookup __ThisInstrEnc rs = __A64 ->
  user_branch rs -> valid_flags rs ->
  (check_high rs t <-> t = high_result rs).
Proof.
  intros F E U V. unfold check_high,high_result.
  rewrite (fragment_step _ _ _ _ (register_set SEE 69 (reset (clear_branch rs)))).
  - unfold pc_after,reset,clear_branch. simplify_regs. reflexivity.
  - exact F.
  - intro pc. apply fallthrough_safe; unfold user_branch,valid_flags,clear_branch in *; simplify_regs; assumption.
  - intros pc s. apply fallthrough; unfold user_branch,valid_flags,clear_branch in *; simplify_regs; assumption.
  - unfold reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions high_run.
