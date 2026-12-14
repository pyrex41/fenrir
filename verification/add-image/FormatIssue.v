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

Definition emit_at (p:mword 64) d (b:mword 8) : M unit :=
  Mem_set p 1 d b >>
  returnM tt >> read_reg SPESampleInFlight >>= fun flag =>
  if flag then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Definition output_request initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\
    m = emit_at (add_vec (sp rs) (register_lookup R2 rs)) d
      (output_octet (register_lookup R3 rs)).

Lemma issue_character rs pc :
  ready_at rs -> IsAligned__1 (sp rs) 16 = true ->
  stage (output_request (mark_pair 663 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 26)) (cons (Name SEE) nil).
Proof.
  intros Ready Align. rewrite output_store_word. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 663 rs).
  assert (R:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact Ready).
  destruct (proj1 R) as (D&S&L&_).
  assert (Inputs:inputs_ok t).
  { apply prepare_pair;[exact D|exact S|]. unfold sp,t,mark_pair,reset;simplify_regs;exact Align. }
  assert (Index:reads t (fun v => v = register_lookup R2 t) (ExtendReg 2 ExtendType_UXTX 0 64)).
  { apply unsigned_index. apply Lookup. apply Returns. apply subrange_full_64. }
  eapply stage_bind;[apply undef_memop|]. intros ? _.
  eapply stage_bind;[apply undef_flag|]. intros ? _.
  eapply stage_bind;[apply undef_constraint|]. intros ? _.
  unfold execute_aarch64_instrs_memory_single_general_register.
  eapply stage_bind;[exact Index|]. intros i ->.
  eapply stage_bind;[apply undef_word|]. intros ? _.
  eapply stage_bind;[apply undef_octet|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE t) = EL0)
    by (destruct (proj1 D) as (_&_&_&_&_&_&E&_);exact E).
  unfold t,mark_pair in EL. rewrite EL.
  eapply stage_bind;[exact (plain_access t MemOp_STORE (proj1 D) L)|]. intros d Kind.
  eapply stage_bind;[exact (check_and_select t Inputs)|]. intros base ->.
  apply Inspect. apply Stop. split;[reflexivity|].
  exists d. split;[exact Kind|reflexivity].
Qed.
Print Assumptions issue_character.
