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
Theorem prefix_pass x y ram base result rest prev pairs n rs :
  (base <= 64)%nat -> (n < 64)%nat -> request_buffer x y ram ->
  digit_invariant x y base result rest prev pairs (S n) rs ->
  progresses regstate (digit_path ram ++ [decrease_3])%list
    (fun t => prefix_state x y base result rest prev pairs n t /\
      register_lookup _PC t = Ox"0000000000102A30" /\
      ProcState_Z (register_lookup PSTATE t) =
        (if Nat.eqb n 0 then ('b"1") else ('b"0") : mword 1)) rs.
Proof.
  intros Base N Buffer ((R&E&S0&Prev&Ptr&Count&Pairs&Bound&Done)&PC).
  set (i := (base+(64-S n))%nat) in *.
  set (k := 64-Z.of_nat (S n)) in *.
  assert (K:0 <= k < 64) by (unfold k;lia).
  assert (I:(i < 128)%nat) by (unfold i;lia).
  eapply segment_bind;[exact (read_and_advance x y ram rs k _ i R E S0 Ptr PC Buffer I eq_refl K Bound)|].
  intros t (Ready&Enc&Stack&P&F&T1&T2&T3&T6&Val&Limit&Gap).
  eapply segment_step;[intro u; exact (decrease_run_3 t u F Enc)|].
  assert (L:0 < uint (register_lookup R3 t)) by (rewrite T3,Count;lia).
  destruct (decreased_fields_3 t Ready L) as (OK&Dec&Flag).
  rewrite T3,Count in Dec,Flag.
  cbn [progresses]. split.
  - unfold prefix_state. split;[exact OK|].
    unfold decreased_3,pc_next,counted,count_flags,reset,clear_branch,sp.
    simplify_regs. rewrite T1,T2,T6.
    split;[exact Enc|]. split;[exact Stack|]. split;[exact Prev|].
    replace (base+(64-n))%nat with (S i) by (unfold i;lia).
    split;[reflexivity|]. split.
    + unfold decreased_3,pc_next,counted,count_flags,reset,clear_branch in Dec.
      repeat first [rewrite register_lookup_set in Dec|rewrite irrelevant_register_set in Dec by reflexivity].
      rewrite Dec. lia.
    + split;[exact Pairs|]. split.
      * replace (64-Z.of_nat n) with (k+1) by (unfold k;lia). exact Limit.
      * rewrite Val. exact (completes_next _ _ _ _ _ _ Done).
  - split.
    + unfold decreased_3,pc_next,counted,count_flags,reset,clear_branch. simplify_regs. rewrite P. reflexivity.
    + rewrite Flag. destruct (Nat.eqb_spec n 0), (Z.eqb_spec (Z.of_nat (S n)) 1); reflexivity || lia.
Qed.
Print Assumptions prefix_pass.
