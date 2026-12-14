(* Read the command pointer from the incoming information block. *)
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
Require Import InputRead InputStage.
Require Import InputFinish InputWord EntryParser.
Lemma command_transfer pc :
  __DecodeA64 pc (wrapper_word 1) = SEE_guard 630 get_command.
Proof. rewrite load_input_pointer. reflexivity. Qed.

Definition command_read ram initial s (m:Mon unit) :=
  s = initial /\ exists d, plain_gpr MemOp_LOAD d /\ m = read_command info_slot d /\
    reload ram d (input_loaded s) tt s m input_trace.

Lemma decode_input rs pc ram :
  ready_at rs -> register_lookup R0 rs = info_slot -> points_to_input ram ->
  stage (command_read ram (mark_pair 630 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 1)) (cons (Name SEE) nil).
Proof.
  intros R Base Bytes. rewrite command_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 630 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (P:input_address t = info_slot).
  { unfold input_address,t,mark_pair,reset. simplify_regs. rewrite Base.
    apply stdpp.bitvector.definitions.bv_eq. vm_compute. reflexivity. }
  destruct (proj1 Ready) as (D&S&L&_).
  eapply refine_stage;[apply serve_command;[exact (proj1 D)|exact L|]|].
  - apply can_load;[exact (access_ready _ D S)|].
    change (IsAligned__1 (input_address t) 8 = true). rewrite P. vm_compute. reflexivity.
  - intros s m (->&d&A&->).
    change (command_read ram t t (read_command (input_address t) d)).
    rewrite P. split;[reflexivity|]. exists d. split;[exact A|]. split;[reflexivity|].
    exact (finish_input _ _ _ Ready A Bytes).
Qed.
Print Assumptions command_transfer.
Print Assumptions decode_input.
