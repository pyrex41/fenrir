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
Require Import CountStep CountResult.
Lemma flags_ready f rs : ready_at rs -> ready_at (count_flags f rs).
Proof. unfold count_flags. apply ready_nzcv. Qed.
Print Assumptions flags_ready.

Definition decrease_3 := fragment (ranged (count_writes R3)) (wrapper_word 13).
Definition decreased_3 rs := pc_next (counted R3 (clear_branch rs)).
Lemma decrease_run_3 rs t :
  fetched rs (wrapper_word 13) -> register_lookup __ThisInstrEnc rs = __A64 ->
  (decrease_3 rs t <-> t = decreased_3 rs).
Proof.
  intros F E. unfold decrease_3,decreased_3.
  rewrite (fragment_step _ _ _ _ (counted R3 (clear_branch rs))).
  - unfold pc_after,counted,count_flags,reset,clear_branch. simplify_regs. reflexivity.
  - exact F.
  - intro pc. apply count_safe_3.
  - intros pc s. apply count_exec_3.
  - unfold counted,count_flags,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions decrease_run_3.

Lemma decreased_fields_3 rs :
  ready_at rs -> 0 < uint (register_lookup R3 rs) ->
  ready_at (decreased_3 rs) /\
  counter_result R3 (decreased_3 rs) (uint (register_lookup R3 rs)).
Proof.
  intros R P. unfold decreased_3,pc_next. split.
  - unfold counted. preserve_ready. apply flags_ready.
    unfold reset,clear_branch. preserve_ready. exact R.
  - assert (L:0 < uint (register_lookup R3 (clear_branch rs))).
    { unfold clear_branch. simplify_regs. exact P. }
    pose proof (counter_result_3 0 _ _ L (proj2 (count_exec_3 0 _ _) eq_refl)) as H.
    unfold counter_result,clear_branch in *. simplify_regs.
    rewrite irrelevant_register_set in H by reflexivity. exact H.
Qed.
Print Assumptions decreased_fields_3.

Definition decrease_6 := fragment (ranged (count_writes R6)) (wrapper_word 15).
Definition decreased_6 rs := pc_next (counted R6 (clear_branch rs)).
Lemma decrease_run_6 rs t :
  fetched rs (wrapper_word 15) -> register_lookup __ThisInstrEnc rs = __A64 ->
  (decrease_6 rs t <-> t = decreased_6 rs).
Proof.
  intros F E. unfold decrease_6,decreased_6.
  rewrite (fragment_step _ _ _ _ (counted R6 (clear_branch rs))).
  - unfold pc_after,counted,count_flags,reset,clear_branch. simplify_regs. reflexivity.
  - exact F.
  - intro pc. apply count_safe_6.
  - intros pc s. apply count_exec_6.
  - unfold counted,count_flags,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions decrease_run_6.

Lemma decreased_fields_6 rs :
  ready_at rs -> 0 < uint (register_lookup R6 rs) ->
  ready_at (decreased_6 rs) /\
  counter_result R6 (decreased_6 rs) (uint (register_lookup R6 rs)).
Proof.
  intros R P. unfold decreased_6,pc_next. split.
  - unfold counted. preserve_ready. apply flags_ready.
    unfold reset,clear_branch. preserve_ready. exact R.
  - assert (L:0 < uint (register_lookup R6 (clear_branch rs))).
    { unfold clear_branch. simplify_regs. exact P. }
    pose proof (counter_result_6 0 _ _ L (proj2 (count_exec_6 0 _ _) eq_refl)) as H.
    unfold counter_result,clear_branch in *. simplify_regs.
    rewrite irrelevant_register_set in H by reflexivity. exact H.
Qed.
Print Assumptions decreased_fields_6.
