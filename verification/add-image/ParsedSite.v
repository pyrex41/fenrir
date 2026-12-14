(* Execute the diagnostic location store after the parsed save. *)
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
Require Import WrapperOverflow SailSize.
Require Import ReporterWalks.
Require Import ParsedSave.
Lemma parsed_to_site x y ram rs : reporter_ready rs ->
  stage (save_to_site (sample_layout x y) ram (mark_pair 616 rs)) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intro T. pose proof (parsed_save x y ram rs T) as S.
  destruct T as (((D&_)&_)&E&PC&_).
  destruct (from_saved_state rs D PC E) as (M&N).
  eapply refine_stage;[exact S|]. intros s m W.
  split;[exact W|]. split;[exact M|].
  intros target U. pose proof (N target U) as L. split;[exact L|].
  destruct L as (_&Msg&Slot&_). unfold write_site. now rewrite Msg,Slot.
Qed.
Print Assumptions parsed_to_site.
Definition reporter_site x y ram rs :=
  stage (through_site (sample_layout x y) ram (mark_pair 616 rs)) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).

Theorem parsed_site x y ram rs : reporter_ready rs -> reporter_site x y ram rs.
Proof.
  intro T. pose proof (parsed_to_site x y ram rs T) as S.
  destruct T as (Ready&E&PC&_).
  pose proof (ready_after _ (reporter_mark rs Ready)) as R.
  unfold reporter_site.
  set (t:=mark_pair 616 rs).
  assert (P:register_lookup _PC (after_save t) = Ox"0000000000102AF4").
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs. rewrite PC. reflexivity. }
  assert (Enc:register_lookup __ThisInstrEnc (after_save t) = __A64).
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs. exact E. }
  eapply refine_stage;[exact S|]. intros s m C.
  split;[exact C|]. intros target U.
  destruct C as (_&_&N). destruct (N target U) as ((Node&Msg&Slot&_)&Write).
  split.
  - apply store_location;[|exact Slot|exact Msg].
    rewrite (proj1 (materialize_iff _ _ (proj1 (proj1 R)) P Enc) U).
    apply ready_location. exact R.
  - unfold write_site,site_mark,reset. simplify_regs. exact Write.
Qed.
Print Assumptions parsed_site.
