(* One byte at the current command cursor. *)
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

Require Import LocationRead.
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import FormatIssue ByteReply OutputRun ScanReply ByteWrite ResultStore.

Require Import StoreReturn FormatByte.
Require Import DecodeOutput.
Require Import PutCharacter Segment SegmentLift SegmentBind FormatReady OutputFrame OutputDigit.
Require Import CharacterWritten ShiftPath.
Require Import FormatBranch OutputDecision.
Require Import WriteShift OutputTurn Countdown Request. Require Call.
Require Import FormatLoop DigitRead DiagnosticBytes Coq.Lists.List.
Lemma readback_exact ram base (xs:list Z) n :
  List.length xs = n ->
  (forall i, (i < n)%nat -> ram (base + Z.of_nat i) = List.nth i xs 0) ->
  DiagnosticBytes.bytes ram base n = xs.
Proof.
  intros Len At.
  assert (L:forall b, List.length (DiagnosticBytes.bytes ram b n) = n).
  { clear Len At. induction n;intros b;[reflexivity|]. cbn [DiagnosticBytes.bytes List.length].
    now rewrite IHn. }
  apply List.nth_ext with (d:=0) (d':=0).
  - now rewrite L.
  - intros i H. rewrite L in H. rewrite nth_memory by exact H. now apply At.
Qed.
Print Assumptions readback_exact.

Definition buffer_ready initial z (s:format_state) :=
  let '(t,out) := s in
  ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
  register_lookup _PC t = Ox"0000000000102A6C" /\
  uint (sp t) = result_base /\ uint (register_lookup R2 t) = 0 /\
  DiagnosticBytes.bytes out (uint (sp t)) 64 = Request.bits z /\
  (forall p, p < result_base \/ result_base+64 <= p -> out p = initial p).

Theorem compiled_buffer rs ram z :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (sp rs) = result_base -> uint (register_lookup R0 rs) = z mod modulus ->
  uint (register_lookup R2 rs) = 64 ->
  progresses format_state format_loop (buffer_ready ram z) (rs,ram).
Proof.
  intros R E P B Q N.
  eapply segment_map;[exact (compiled_format rs ram z R E P B Q N)|].
  intros [t out] (T&Enc&PC&Base&Zero&Digits&Frame).
  unfold buffer_ready. split;[exact T|]. split;[exact Enc|]. split;[exact PC|].
  split;[exact Base|]. split;[exact Zero|]. split;[|exact Frame].
  rewrite Base. apply readback_exact;[apply Request.encode_length|exact Digits].
Qed.
Print Assumptions compiled_buffer.
