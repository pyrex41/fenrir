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
Definition digit_fields rs value :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup _PC rs = Ox"0000000000102A18" /\ fetched rs (wrapper_word 8) /\
  uint (register_lookup R4 rs) = value /\ (value = 48 \/ value = 49).

Theorem load_fields x y ram rs i :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 -> sp rs = caller_slot ->
  register_lookup R2 rs = request_at i -> register_lookup _PC rs = Ox"0000000000102A14" ->
  request_buffer x y ram -> (i < 128)%nat ->
  progresses regstate (fetch_digit ram :: nil)%list
    (fun t => digit_fields t (List.nth i (Request.request x y) 0) /\
      register_lookup R0 t = register_lookup R0 rs /\ register_lookup R1 t = register_lookup R1 rs /\
      register_lookup R2 t = register_lookup R2 rs /\ register_lookup R3 t = register_lookup R3 rs /\
      register_lookup R6 t = register_lookup R6 rs) rs.
Proof.
  intros R E S B P Buffer L.
  eapply segment_step;[intro t;exact (fetch_digit_iff x y ram rs i t R E B P Buffer ltac:(lia))|].
  cbn [progresses]. unfold digit_fields,after_digit,pc_next,digit_final,clear_guard,mark_pair,reset,clear_branch.
  split;[split;[preserve_ready;exact R|]|simplify_regs;now repeat split].
  unfold sp,fetched. simplify_regs. rewrite P.
  split;[exact E|]. split;[exact S|]. split;[reflexivity|].
  split;[vm_compute;reflexivity|]. rewrite widened_value,request_octet_value.
  split;[reflexivity|exact (request_digit x y i L)].
Qed.
Print Assumptions load_fields.

Definition first_read x y rs :=
  digit_fields rs (List.nth 0 (Request.request x y) 0) /\
  register_lookup R0 rs = Ox"0000000000000000" /\
  register_lookup R1 rs = Ox"0000000000000000" /\
  register_lookup R2 rs = cmd_pointer /\
  register_lookup R3 rs = Ox"0000000000000040" /\
  register_lookup R6 rs = Ox"0000000000000002".

Theorem counters_and_first_byte x y ram rs :
  command_ready rs -> request_buffer x y ram ->
  progresses regstate (counter_path ++ [fetch_digit ram])%list (first_read x y) rs.
Proof.
  intros Ready Buffer. eapply segment_bind;[exact (counters_to_digit rs Ready)|].
  intros t (R&E&S&N&B&Prev&A&Count&P&Fetch).
  assert (Cursor:register_lookup R2 t = request_at 0).
  { rewrite B. apply bv_eq. vm_compute. reflexivity. }
  eapply segment_map;[exact (load_fields x y ram t 0 R E S Cursor P Buffer ltac:(lia))|].
  intros u (Fields&H0&H1&H2&H3&H6).
  unfold first_read. rewrite H0,H1,H2,H3,H6. now repeat first [assumption|split].
Qed.
Print Assumptions counters_and_first_byte.
