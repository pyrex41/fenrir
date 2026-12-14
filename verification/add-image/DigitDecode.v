(* Connect the operand byte load to the request at the current cursor. *)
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

Require Import DigitWord DigitStage DigitRead DigitWindow EntryBuffer.
Lemma digit_transfer pc :
  __DecodeA64 pc (wrapper_word 7) = SEE_guard 633 get_digit.
Proof. rewrite load_digit. reflexivity. Qed.

Lemma digit_exact rs i :
  register_lookup R2 rs = request_at i -> digit_address rs = request_at i.
Proof.
  intro H. unfold digit_address. rewrite H.
  apply bv_add_0_r. reflexivity.
Qed.

Definition at_digit x y i ram initial s m :=
  s = initial /\ ready_at s /\ exists d, plain_gpr MemOp_LOAD d /\
    m = read_digit (request_at i) d /\
    stage (loaded_octet s ram (request_at i) d (request_octet x y i)) s
      (single_octet (request_at i) d) (cons (Name InGuardedPage) nil).

Theorem decode_digit x y rs ram pc i :
  ready_at rs -> register_lookup R2 rs = request_at i ->
  (i <= 128)%nat -> request_buffer x y ram ->
  stage (at_digit x y i ram (mark_pair 633 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 7)) (cons (Name SEE) nil).
Proof.
  intros R B L Buffer. rewrite digit_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 633 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (Addr:digit_address t = request_at i).
  { apply digit_exact;unfold t,mark_pair,reset;simplify_regs;assumption. }
  destruct (proj1 Ready) as (D&S&Labels&_).
  eapply refine_stage;[apply serve_digit|].
  - exact (proj1 D).
  - exact Labels.
  - intros d Kind. apply octet_dispatch;[exact Kind|apply aligned_iff;[lia|apply Z.mod_1_r]|].
    exact (proj2 (proj1 (access_ready _ D S))).
  - intros s m (->&d&Kind&->). split;[reflexivity|]. split;[exact Ready|].
    exists d. split;[exact Kind|]. split;[rewrite <- Addr;reflexivity|exact (command_octet x y _ ram _ i Ready Kind Buffer L)].
Qed.
Print Assumptions digit_exact.
Print Assumptions digit_transfer.
Print Assumptions decode_digit.
