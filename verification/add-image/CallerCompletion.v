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
Require Import CallerDecode RuntimeReturn OverflowStatus SiteDelivery.
Require Import ReturnStatus.

Definition caller_completion code ram rs :=
  let initial := mark_pair 628 rs in
  let op := __DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 47) in
  stage (fun s m => caller_read ram runtime_link initial s m /\ returns_status code s)
    (reset rs) op (cons (Name SEE) nil) /\
  sexec (reset rs) op (caller_loaded initial runtime_link) tt.

Theorem wrapper_completion code ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = caller_slot -> register_lookup _PC rs = Ox"0000000000102AB4" ->
  register_lookup R0 rs = code -> load 8 ram (uint caller_slot) = uint runtime_link ->
  fetched rs (wrapper_word 47) /\
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt -> caller_completion code ram z.
Proof.
  intros R E Stack P Status Bytes.
  split;[unfold fetched;rewrite P;vm_compute;reflexivity|].
  split;[eexists;apply clear_step;reflexivity|].
  intros z H. apply clear_step in H. subst z.
  assert (A:ready_at (clear_branch rs)) by (unfold clear_branch;preserve_ready;exact R).
  assert (B:sp (clear_branch rs) = caller_slot)
    by (unfold sp,clear_branch;simplify_regs;exact Stack).
  pose proof (decode_caller _ (uint (register_lookup _PC (clear_branch rs))) ram runtime_link A B Bytes) as C.
  split.
  - eapply refine_stage;[exact C|]. intros s m Read. split;[exact Read|].
    destruct Read as ((->&_)&_). exact (advance_with_status code rs R E Stack P Status).
  - eapply stage_run;[exact C|]. intros s m ((->&d&Kind&Rest)&All).
    exact (reload_run _ _ _ _ _ _ _ _ (All d Kind Rest)).
Qed.
Print Assumptions wrapper_completion.
