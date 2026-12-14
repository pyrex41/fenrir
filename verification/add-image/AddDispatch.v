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
Require Import EndPath AddEntry.
Require Import AddLink.
Require Import ParsedSum.
Require Import ParsedOverflow.
(* Select the continuation from the executed branch, without input
   operands or a source-level prediction in the transition. *)
Definition resume_add mid last :=
  if Z.eqb (uint (register_lookup _PC mid)) 0x102ae8 then suffix mid last
  else if Z.eqb (uint (register_lookup _PC mid)) 0x102adc then route mid last
  else False.

Definition add_outcome x y last :=
  (I64 (x+y) /\ sum_return x y last) \/
  (~ I64 (x+y) /\ report_start last).

Lemma callee_dispatch x y rs :
  I64 x -> I64 y -> callee x y rs ->
  progresses regstate [loaded_opening;resume_add]%list (add_outcome x y) rs.
Proof.
  intros X Y (_&H&S0&A&B&_).
  eapply segment_step;[intro t;exact (loaded_prefix rs t H)|].
  destruct (AddFlag.flag_correct x y X Y) as (Bad&Low).
  destruct (AddFlag.overflow_bit x y) eqn:F.
  - assert (O:over rs) by (unfold over;now rewrite A,B).
    destruct (at_restore _ H O) as (SP&U&P&E&R&L).
    destruct (route_result _ SP U P E) as (Run&All).
    cbn [progresses]. unfold resume_add. rewrite P.
    change ((exists t, route (selected rs) t) /\
      (forall t, route (selected rs) t -> add_outcome x y t)).
    split;[exact Run|]. intros t Path. right. split;[apply Bad;reflexivity|].
    specialize (All t Path). unfold sp in S0. rewrite R,L,S0 in All. exact All.
  - assert (N:no_overflow rs) by (unfold no_overflow;now rewrite A,B).
    destruct (in_range _ H N) as (Ord&P&E&SP&Val).
    destruct (suffix_result _ Ord P E) as (Run&All).
    cbn [progresses]. unfold resume_add. rewrite P.
    change ((exists t, suffix (selected rs) t) /\
      (forall t, suffix (selected rs) t -> add_outcome x y t)).
    split;[exact Run|]. intros t Path. left. split.
    + assert (D: ~ ~ I64 (x+y)) by (intro Hbad; apply Bad in Hbad;discriminate).
      unfold I64 in *. lia.
    + destruct (All t Path) as (PC&Ret&Status&LR&Stack).
      destruct Ord as (_&_&Link). rewrite Link in LR. rewrite SP in Stack.
      rewrite A,B,(Low eq_refl) in Val. rewrite <- Ret in Val.
      exact (conj PC (conj Status (conj LR (conj (eq_trans Stack S0) Val)))).
Qed.
Print Assumptions callee_dispatch.
