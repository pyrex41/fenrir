(* Return from the location helper with the actual post-store registers. *)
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
Require Import ReporterReturn WrapperSelect.
Definition error_branch rs last :=
  fragment (strict report_writes) (wrapper_word 20) rs last.
Lemma branch_fragment rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = Ox"0000000000000001" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (error_branch rs last <-> last = at_prefix (clear_branch rs)).
Proof.
  intros U P F E.
  assert (V:user_branch (clear_branch rs)) by
    (unfold user_branch,clear_branch;simplify_regs;exact U).
  assert (C:register_lookup _PC (clear_branch rs) = Ox"0000000000102A48")
    by (unfold clear_branch;simplify_regs;exact P).
  assert (B:register_lookup R1 (clear_branch rs) = Ox"0000000000000001")
    by (unfold clear_branch;simplify_regs;exact F).
  unfold error_branch. rewrite (fragment_step _ _ _ _ (at_prefix (clear_branch rs))).
  - unfold pc_after,at_prefix. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply select_safe;assumption.
  - intros pc s. apply select_error;assumption.
  - unfold at_prefix,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions branch_fragment.
Require Import CallerReady.
Theorem after_report z last :
  ready_at z -> register_lookup _PC z = Ox"0000000000102B00" ->
  register_lookup __ThisInstrEnc z = __A64 ->
  finish_report z last ->
  (exists next, error_branch last next) /\
  forall next, error_branch last next ->
    ready_at next /\ fetched next (wrapper_word 35) /\
    register_lookup _PC next = Ox"0000000000102A84" /\
    register_lookup __ThisInstrEnc next = __A64 /\ sp next = sp last.
Proof.
  intros R P E End.
  destruct (caller_ready _ _ R P E End) as (Ready&Enc&PC&Flag).
  pose proof (branch_fragment last) as Branch.
  assert (K:forall s, error_branch last s <-> s = at_prefix (clear_branch last))
    by (intro s; exact (Branch s (proj1 (proj1 (proj1 Ready))) PC Flag Enc)).
  split;[eexists;apply K;reflexivity|].
  intros next H. apply K in H. subst next. split.
  - unfold at_prefix,reset,clear_branch. preserve_ready. exact Ready.
  - unfold fetched,sp,at_prefix,reset,clear_branch. simplify_regs.
    split;[vm_compute;reflexivity|]. split;[reflexivity|now split].
Qed.
Print Assumptions after_report.
