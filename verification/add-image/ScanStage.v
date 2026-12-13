(* Decode the indexed byte load and expose its read continuation. *)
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
Definition indexed_address rs := add_vec (register_lookup R0 rs) (register_lookup R1 rs).
Definition aligned_octet rs p :=
  forall d, AccessDescriptor_acctype d = AccessType_GPR ->
    reaches rs (single_octet p d) (Mem_read p 1 d).
Definition read_indexed p d : M unit :=
  (autocast_m (T:=mword) (single_octet p d) >>= fun v : bits 8 =>
    X_set 2 32 (zero_extend v 32)) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition indexed_result initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_LOAD d /\ m = read_indexed (indexed_address rs) d.
Definition get_octet : M unit :=
  undefined_MemOp tt >>= fun _ => undefined_bool tt >>= fun _ =>
  undefined_Constraint tt >>= fun _ =>
  ExtendReg 1 ExtendType_UXTX 0 64 >>= fun offset =>
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 8) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_LOAD false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  X_read 0 64 >>= fun base =>
  (autocast_m (T:=mword) (Mem_read (add_vec base offset) 1 d)
    >>= fun v : bits 8 => X_set 2 32 (zero_extend v 32)) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Lemma serve_octet rs :
  user_branch rs -> labels rs -> aligned_octet rs (indexed_address rs) ->
  stage (indexed_result rs) rs get_octet nil.
Proof.
  intros U L Al. unfold get_octet.
  assert (Base:reads rs (fun v => v = register_lookup R0 rs) (X_read 0 64)).
  { apply Lookup. apply Returns. apply subrange_full_64. }
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
  eapply stage_bind; [apply scan_offset|]. intros offset ->.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_octet|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E).
  rewrite EL. eapply stage_bind; [exact (plain_access rs MemOp_LOAD U L)|]. intros d D.
  eapply stage_bind; [exact Base|]. intros base ->.

  eapply stage_tail.
  - unfold bind0,autocast_m. apply carry. apply carry. apply carry. apply carry.
    exact (Al d (proj1 (proj1 (proj1 D)))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions serve_octet.

Lemma indexed_transfer pc :
  __DecodeA64 pc (wrapper_word 41) = SEE_guard 656 get_octet.
Proof. rewrite scan_byte_word. reflexivity. Qed.
Print Assumptions indexed_transfer.
