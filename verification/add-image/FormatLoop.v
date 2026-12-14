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
Definition format_state := (regstate * memory)%type.
Definition format_body n :=
  List.app write_shift (List.map (keep_second regstate memory)
    (cons (output_again (more_digits n)) nil)).
Definition formatting initial u n (s:format_state) :=
  let '(rs,ram) := s in
  let j := (64-n)%nat in
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup _PC rs = format_pc n /\ uint (sp rs) = result_base /\
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j /\
  uint (register_lookup R2 rs) = Z.of_nat n /\
  written_suffix initial ram result_base 64 u j.

Lemma format_iteration initial u n s :
  (n < 64)%nat -> formatting initial u (S n) s ->
  progresses format_state (format_body n) (formatting initial u n) s.
Proof.
  destruct s as [rs ram]. intros L (R&E&P&B&Q&N&Frame).
  set (j:=(64-S n)%nat).
  assert (Index:uint (register_lookup R2 rs) = Z.of_nat (64-j)) by (unfold j;lia).
  unfold format_body.
  eapply segment_bind;[exact (write_shift_progress initial ram rs u j R E P Q
    ltac:(unfold j;lia) Index B Frame)|].
  intros [t m] (T&Enc&Base&Quot&Count&PC&Mem).
  replace (64-S j)%nat with n in Count by (unfold j;lia).
  eapply segment_map;[exact (lift_progress _ _ _ _ _ m (output_turn t n T Enc PC Count))|].
  intros [v out] [Facts Eq]. cbn [fst snd] in Facts,Eq. subst out.
  destruct Facts as (V&Code&Stack&Value&I&End).
  unfold formatting. rewrite Stack,Value,I.
  replace (64-n)%nat with (S j) by (unfold j;lia).
  exact (conj V (conj Code (conj End (conj Base (conj Quot (conj Count Mem)))))).
Qed.
Print Assumptions format_iteration.

Definition format_loop := countdown format_state format_body 64.
Theorem compiled_format rs ram z :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (sp rs) = result_base -> uint (register_lookup R0 rs) = z mod modulus ->
  uint (register_lookup R2 rs) = 64 ->
  progresses format_state format_loop
    (fun s => let '(t,out) := s in
      ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
      register_lookup _PC t = Ox"0000000000102A6C" /\
      uint (sp t) = result_base /\ uint (register_lookup R2 t) = 0 /\
      (forall i, (i < 64)%nat -> out (result_base + Z.of_nat i) = List.nth i (Request.bits z) 0) /\
      (forall p, p < result_base \/ result_base+64 <= p -> out p = ram p)) (rs,ram).
Proof.
  intros R E P B Q N.
  assert (Start:formatting ram (z mod modulus) 64 (rs,ram)).
  { unfold formatting. split;[exact R|]. split;[exact E|]. split;[exact P|].
    split;[exact B|]. split.
    - change (uint (register_lookup R0 rs) = (z mod modulus) / 1). now rewrite Z.div_1_r.
    - split;[exact N|apply suffix_empty]. }
  eapply segment_map;[exact (countdown_progress format_state format_body _ 64 _ Start
    (fun n s => format_iteration ram (z mod modulus) n s))|].
  intros [t out] (T&Enc&PC&Base&_&Zero&Frame).
  exact (conj T (conj Enc (conj PC (conj Base (conj Zero (suffix_complete ram out result_base z Frame)))))).
Qed.
Print Assumptions compiled_format.
