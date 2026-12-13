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
Definition after_location target := pc_next (clear_guard (site_mark target)).
Definition returns_to_load target s :=
  fragment (ranged ret_writes) (at_setter 2) (after_location target) s.

Lemma after_helper t target :
  ready_at t -> register_lookup _PC t = Ox"0000000000102AF0" ->
  register_lookup __ThisInstrEnc t = __A64 ->
  materialize (after_save t) target ->
  (exists s, returns_to_load target s) /\
  forall s, returns_to_load target s ->
    ready_at s /\ fetched s (at_body 12) /\
    sp s = down (sp t) /\ register_lookup _PC s = Ox"0000000000102B00" /\
    register_lookup __ThisInstrEnc s = __A64.
Proof.
  intros R PC E M. pose proof (ready_after _ R) as A.
  assert (P:register_lookup _PC (after_save t) = Ox"0000000000102AF4").
  { unfold after_save,pc_next,clear_guard. simplify_regs. rewrite PC. reflexivity. }
  assert (Enc:register_lookup __ThisInstrEnc (after_save t) = __A64).
  { unfold after_save,pc_next,clear_guard. simplify_regs. exact E. }
  pose proof (proj1 (proj1 A)) as D.
  destruct (site_address _ D P Enc) as (_&K).
  destruct (K _ M) as (Addr&_&_&_&LR&S).
  pose proof (proj1 (materialize_iff _ _ D P Enc) M) as Eq.
  assert (L:ready_at (after_location target)).
  { unfold after_location,pc_next,clear_guard. preserve_ready. rewrite Eq. now apply ready_location. }
  assert (TE:register_lookup __ThisInstrEnc target = __A64).
  { rewrite Eq. expand_site. exact Enc. }
  assert (Back:forall s, returns_to_load target s <->
      s = linked_back (clear_branch (after_location target))).
  { intro s. apply helper_fragment;[exact (proj1 (proj1 L))| | |];
      unfold after_location,pc_next,clear_guard,site_mark,reset; simplify_regs;
      [exact LR|rewrite Addr;reflexivity|exact TE]. }
  split.
  - eexists. apply Back. reflexivity.
  - intros s B. apply Back in B. subst s. split.
    + unfold linked_back,clear_branch,reset. preserve_ready. exact L.
    + unfold fetched,sp,linked_back,clear_branch,after_location,pc_next,clear_guard,site_mark,reset.
      simplify_regs. rewrite S. unfold after_save,pc_next. simplify_regs.
      split;[vm_compute;reflexivity|]. split;[reflexivity|now split].
Qed.
Print Assumptions after_helper.
