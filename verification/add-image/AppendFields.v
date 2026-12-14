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
Definition append_bit := fragment (ranged (page_writes (Name R0))) (wrapper_word 11).

Theorem append_fields rs k a b :
  accumulator_ready rs b -> uint (register_lookup R0 rs) = a ->
  0 <= k < 64 -> 0 <= a < 2^k ->
  progresses regstate [append_bit]%list
    (fun t => ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\ sp t = caller_slot /\
      register_lookup _PC t = Ox"0000000000102A28" /\ fetched t (wrapper_word 12) /\
      register_lookup R1 t = register_lookup R1 rs /\
      register_lookup R2 t = register_lookup R2 rs /\
      register_lookup R3 t = register_lookup R3 rs /\
      register_lookup R6 t = register_lookup R6 rs /\
      let v := uint (register_lookup R0 t) in
      v = 2*a+b /\ 0 <= v < 2^(k+1) /\
      2^(k+1) - v = next_gap (2^k-a) b) rs.
Proof.
  intros (R&E&S&P&F&V&B) X K A.
  eapply segment_step with (result:=pc_next (appended (clear_branch rs))).
  - intro t. unfold append_bit.
    rewrite (fragment_step _ _ _ _ (appended (clear_branch rs))).
    + unfold pc_after,appended,reset,clear_branch. simplify_regs. reflexivity.
    + exact F.
    + intro pc. apply append_safe.
    + intros pc s. apply append_step.
    + unfold appended,reset,clear_branch. simplify_regs. exact E.
  - pose proof (append_gap 0 rs (appended rs) k a b K A B X V
      (proj2 (append_step 0 rs _) eq_refl)) as G.
    cbn [progresses]. unfold pc_next,appended,reset,clear_branch in *.
    split;[preserve_ready;exact R|].
    unfold sp,fetched. simplify_regs. rewrite P.
    split;[exact E|]. split;[exact S|]. split;[reflexivity|].
    split;[vm_compute;reflexivity|]. do 4 (split;[reflexivity|]).
    rewrite register_lookup_set in G. exact G.
Qed.
Print Assumptions append_fields.
