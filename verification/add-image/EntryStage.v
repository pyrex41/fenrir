(* The wrapper stores the runtime link before parsing the two operands. *)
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
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import EntryWord RuntimeReturn.
Definition save_link : M unit :=
  undefined_MemOp tt >>= fun _ => undefined_bool tt >>= fun _ =>
  undefined_Constraint tt >>= fun _ =>
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_STORE false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  (CheckSPAlignment tt >> SP_read tt) >>= fun base =>
  (X_read 30 64 >>= fun src =>
   Mem_set (down base) 8 d (autocast (T:=mword) src)) >>
  (returnM (down base) >>= fun ptr => SP_set ptr) >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Lemma link_transfer pc :
  __DecodeA64 pc (wrapper_word 0) = SEE_guard 647 save_link.
Proof. rewrite save_caller. reflexivity. Qed.

Definition link_rest p d link : M unit :=
  single_write p d link >>
  (returnM p >>= fun ptr => SP_set ptr) >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition link_request initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\
    m = link_rest (down (sp rs)) d (register_lookup R30 rs).
Lemma serve_link rs :
  user_branch rs -> labels rs -> inputs_ok rs ->
  SailAccess.aligned_write rs (down (sp rs)) ->
  stage (link_request rs) rs save_link nil.
Proof.
  intros U L Inputs Al. unfold save_link.
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E).
  rewrite EL. eapply stage_bind; [exact (plain_access rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select rs Inputs)|]. intros base ->.
  apply Inspect. rewrite subrange_full_64.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry.
    exact (Al d (register_lookup R30 rs) (proj1 (proj1 (proj1 D)))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions link_transfer.
Print Assumptions serve_link.
