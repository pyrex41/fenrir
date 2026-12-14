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
Definition digit_address rs := add_vec (register_lookup R2 rs) (Ox"0000000000000000").
Definition read_digit p d : M unit :=
  (autocast_m (T:=mword) (single_octet p d) >>= fun v : bits 8 =>
    X_set 4 32 (zero_extend v 32)) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition digit_result initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_LOAD d /\ m = read_digit (digit_address rs) d.
Definition get_digit : M unit :=
  undefined_MemOp tt >>= fun _ => undefined_bool tt >>= fun _ =>
  undefined_Constraint tt >>= fun _ =>
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 8) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_LOAD false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  X_read 2 64 >>= fun base =>
  (autocast_m (T:=mword) (Mem_read (add_vec base (Ox"0000000000000000")) 1 d)
    >>= fun v : bits 8 => X_set 4 32 (zero_extend v 32)) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Lemma serve_digit rs :
  user_branch rs -> labels rs -> aligned_octet rs (digit_address rs) ->
  stage (digit_result rs) rs get_digit nil.
Proof.
  intros U L Al. unfold get_digit.
  assert (Base:reads rs (fun v => v = register_lookup R2 rs) (X_read 2 64)).
  { apply Lookup. apply Returns. apply subrange_full_64. }
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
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
Print Assumptions serve_digit.
