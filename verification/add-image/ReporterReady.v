(* Preserve machine readiness on the overflow path from parsed operands. *)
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
Require Import ParsedOverflow SuccessReady.
Lemma routed_ready rs last :
  ready_at rs -> entry_state rs -> over rs -> overflow_prefix rs last ->
  ready_at last /\ register_lookup __ThisInstrEnc last = __A64.
Proof.
  intros R Entry O (mid&Open&End).
  apply (loaded_prefix _ _ Entry) in Open. subst mid.
  destruct (at_restore _ Entry O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in End. subst last.
  pose proof (selected_ready _ R) as Mid.
  unfold before_push,redirect,at_report,fail_code,back,pc_next,restored,marked,reset,clear_branch.
  split;[preserve_ready;exact Mid|simplify_regs;exact E].
Qed.
Print Assumptions routed_ready.

Definition reporter_ready t :=
  ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\ report_start t.
Theorem parsed_reporter_ready x y ram rs :
  I64 x -> I64 y -> ~ I64 (x+y) -> command_ready rs -> request_buffer x y ram ->
  progresses regstate (enter_add ram ++ [overflow_prefix])%list reporter_ready rs.
Proof.
  intros X Y Bad R B.
  pose proof (proj2 (proj1 (AddFlag.flag_correct x y X Y)) Bad) as Flag.
  eapply segment_bind;[exact (enter_compiled_add x y ram rs X Y R B)|].
  intros t (Ready&Entry&Stack&A&C&_).
  assert (O:over t) by (unfold over;now rewrite A,C).
  destruct (at_restore _ Entry O) as (SP&U&P&E&Saved&Link).
  destruct (route_result _ SP U P E) as ([last Run]&All).
  split.
  - exists last,(selected t). split;[apply (loaded_prefix _ _ Entry);reflexivity|exact Run].
  - intros z H. destruct (routed_ready t z Ready Entry O H) as (Rz&Ez).
    split;[exact Rz|]. split;[exact Ez|]. destruct H as (mid&Open&Path). apply (loaded_prefix _ _ Entry) in Open. subst mid.
    specialize (All z Path). unfold sp in Stack. rewrite Saved,Link,Stack in All. exact All.
Qed.
Print Assumptions parsed_reporter_ready.
