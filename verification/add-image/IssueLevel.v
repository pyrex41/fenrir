(* Decode the logging setter with the argument and page from SetterProjection. *)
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

Require Import LevelWord LevelStore.
Definition level_operation d : M unit :=
  Mem_set cell_address 4 d (Ox"00000000") >>
  returnM tt >> read_reg SPESampleInFlight >>= fun flag =>
  if flag then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition level_request (initial rs:regstate) (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\ m = level_operation d.

Lemma undef_four rs : reads rs (fun _ => True) (undefined_bitvector 32).
Proof. read_tree. exact I. Qed.
Print Assumptions undef_four.

Lemma issue_level rs pc :
  ready_at rs -> register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup R1 rs = Ox"0000000000107000" ->
  stage (level_request (mark_pair 648 rs)) (reset rs)
    (__DecodeA64 pc level_word) (cons (Name SEE) nil).
Proof.
  intros Ready Zero Page. rewrite decode_level_word. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 648 rs).
  assert (R:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact Ready).
  destruct (proj1 R) as (D&S&L&_).
  eapply stage_bind;[apply undef_memop|]. intros ? _.
  eapply stage_bind;[apply undef_flag|]. intros ? _.
  eapply stage_bind;[apply undef_constraint|]. intros ? _.
  unfold execute_aarch64_instrs_memory_single_general_immediate_signed_post_idx.
  eapply stage_bind;[apply undef_word|]. intros ? _.
  eapply stage_bind;[apply undef_four|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE t) = EL0)
    by (destruct (proj1 D) as (_&_&_&_&_&_&E&_);exact E).
  unfold t,mark_pair in EL. rewrite EL.
  eapply stage_bind;[exact (plain_access t MemOp_STORE (proj1 D) L)|]. intros d Kind.
  eapply stage_bind;[apply base_read|]. intros base ->.
  apply Inspect. apply Stop. split;[reflexivity|].
  exists d. split;[exact Kind|].
  unfold reset. simplify_regs. rewrite Zero,Page. reflexivity.
Qed.
Print Assumptions issue_level.
