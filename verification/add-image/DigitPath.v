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
Definition digit_path ram :=
  ([fetch_digit ram] ++ ([unbias] ++ ([check_bit;check_high] ++
    ([append_bit] ++ [cursor_step]))))%list.

Theorem read_and_advance x y ram rs k a i :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 -> sp rs = caller_slot ->
  register_lookup R2 rs = request_at i -> register_lookup _PC rs = Ox"0000000000102A14" ->
  request_buffer x y ram -> (i < 128)%nat ->
  uint (register_lookup R0 rs) = a -> 0 <= k < 64 -> 0 <= a < 2^k ->
  let b := List.nth i (Request.request x y) 0 - 48 in
  progresses regstate (digit_path ram)
    (fun t => ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\ sp t = caller_slot /\
      register_lookup _PC t = Ox"0000000000102A2C" /\ fetched t (wrapper_word 13) /\
      register_lookup R1 t = register_lookup R1 rs /\
      register_lookup R2 t = request_at (S i) /\
      register_lookup R3 t = register_lookup R3 rs /\
      register_lookup R6 t = register_lookup R6 rs /\
      let v := uint (register_lookup R0 t) in
      v = 2*a+b /\ 0 <= v < 2^(k+1) /\
      2^(k+1) - v = next_gap (2^k-a) b) rs.
Proof.
  intros R E S0 C P Buffer L X K A b. unfold digit_path.
  eapply segment_bind;[exact (load_fields x y ram rs i R E S0 C P Buffer L)|].
  intros t (D&T0&T1&T2&T3&T6).
  eapply segment_bind;[exact (unbias_fields t _ D)|].
  intros u (Bit&U0&U1&U2&U3&U6).
  eapply segment_bind;[exact (to_accumulator u b Bit)|].
  intros v (Acc&V0&V1&V2&V3&V6).
  assert (Val:uint (register_lookup R0 v) = a) by now rewrite V0,U0,T0.
  assert (Ptr:register_lookup R2 v = request_at i) by now rewrite V2,U2,T2.
  eapply segment_map;[exact (append_and_advance v k a b i Acc Val K A Ptr L)|].
  intros w Result. now rewrite V1,U1,T1,V3,U3,T3,V6,U6,T6 in Result.
Qed.
Print Assumptions read_and_advance.
