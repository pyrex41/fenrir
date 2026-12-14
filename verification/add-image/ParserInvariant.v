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
Definition prefix_state x y base result rest prev pairs n rs :=
  let i := (base + (64-n))%nat in
  let a := uint (register_lookup R0 rs) in
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup R1 rs = prev /\ register_lookup R2 rs = request_at i /\
  uint (register_lookup R3 rs) = Z.of_nat n /\ register_lookup R6 rs = pairs /\
  0 <= a < 2^(64-Z.of_nat n) /\ completes (request x y) i n a result rest.

Definition digit_invariant x y base result rest prev pairs n rs :=
  prefix_state x y base result rest prev pairs n rs /\
  register_lookup _PC rs =
    (if Nat.eqb n 0 then Ox"0000000000102A34" else Ox"0000000000102A14").

Lemma prefix_done x y base result rest prev pairs rs :
  digit_invariant x y base result rest prev pairs 0 rs ->
  uint (register_lookup R0 rs) = result /\
  register_lookup R2 rs = request_at (base+64)%nat /\
  register_lookup _PC rs = Ox"0000000000102A34".
Proof.
  intros ((_&_&_&_&Ptr&_&_&_&Done)&P).
  exact (conj (proj1 (completes_done _ _ _ _ _ Done)) (conj Ptr P)).
Qed.
Print Assumptions prefix_done.

Lemma prefix_initial x y base result rest prev pairs rs :
  completes (request x y) base 64 0 result rest ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 -> sp rs = caller_slot ->
  register_lookup R1 rs = prev -> register_lookup R2 rs = request_at base ->
  register_lookup R3 rs = Ox"0000000000000040" -> register_lookup R6 rs = pairs ->
  register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup _PC rs = Ox"0000000000102A14" ->
  digit_invariant x y base result rest prev pairs 64 rs.
Proof.
  intros Done R E S0 Prev Ptr N Pair A P. split;[|exact P].
  unfold prefix_state. rewrite N,A. replace (base+(64-64))%nat with base by lia.
  repeat first [assumption|reflexivity|split|vm_compute;reflexivity].
Qed.
Print Assumptions prefix_initial.
