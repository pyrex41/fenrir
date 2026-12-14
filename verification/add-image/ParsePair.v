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
Definition operand_path ram again := (read_operand ram ++ finish_operand again)%list.
Definition parse_pair ram :=
  (pair_setup ++ (operand_path ram true ++ operand_path ram false))%list.

Definition both_read x y rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  uint (register_lookup R1 rs) = x mod modulus /\
  uint (register_lookup R0 rs) = y mod modulus /\
  register_lookup R2 rs = request_at 128 /\ uint (register_lookup R6 rs) = 0 /\
  register_lookup _PC rs = Ox"0000000000102A3C" /\ fetched rs (wrapper_word 17).

Lemma operand_path_progress x y ram base result rest prev pairs rs again :
  (base <= 64)%nat -> request_buffer x y ram ->
  completes (request x y) base 64 0 result rest ->
  parser_head pairs (request_at base) prev rs ->
  0 < uint pairs -> negb (Z.eqb (uint pairs) 1) = again ->
  progresses regstate (operand_path ram again) (pair_boundary base result prev pairs again) rs.
Proof.
  intros L B Done Head Pos Test. unfold operand_path.
  eapply segment_bind;[exact (operand_progress x y ram base result rest prev pairs rs L B Done Head)|].
  intros t H. exact (pair_branch _ _ _ _ _ _ H Pos Test).
Qed.
Print Assumptions operand_path_progress.

Theorem parse_pair_progress x y ram rs :
  command_ready rs -> request_buffer x y ram ->
  progresses regstate (parse_pair ram) (both_read x y) rs.
Proof.
  intros Ready B. unfold parse_pair.
  eapply segment_bind;[exact (setup_pair rs Ready)|].
  intros t Head.
  assert (Start:cmd_pointer = request_at 0) by (apply bv_eq;vm_compute;reflexivity).
  rewrite Start in Head.
  eapply segment_bind;[exact (operand_path_progress x y ram 0 _ _ _ _ t true
    ltac:(lia) B (completes_first x y) Head ltac:(vm_compute;reflexivity) eq_refl)|].
  intros u (R&E&S0&X&Prev&Ptr&N&P).
  assert (Next:parser_head (Ox"0000000000000001") (request_at 64) (register_lookup R0 u) u).
  { assert (One:register_lookup R6 u = Ox"0000000000000001").
    { apply bv_eq. rewrite <- word_unsigned. exact N. }
    exact (conj R (conj E (conj S0 (conj One (conj Ptr (conj eq_refl P)))))). }
  eapply segment_map;[exact (operand_path_progress x y ram 64 _ _ _ _ u false
    ltac:(lia) B (completes_second x y) Next ltac:(vm_compute;reflexivity) eq_refl)|].
  intros v (RV&EV&SV&Y&Saved&End&Zero&PC).
  unfold both_read. rewrite Saved.
  split;[exact RV|]. split;[exact EV|]. split;[exact SV|].
  split;[exact X|]. split;[exact Y|]. split;[exact End|]. split;[exact Zero|].
  split;[exact PC|]. unfold fetched. rewrite PC. vm_compute. reflexivity.
Qed.
Print Assumptions parse_pair_progress.
