(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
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
Require Import SiteWalk SiteWrite SailStore.
Definition plain_site initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\ m = site_rest rs d.
Lemma serve_plain rs :
  user_branch rs -> labels rs ->
  SailAccess.aligned_write rs (dest rs) ->
  stage (plain_site rs) rs set_site nil.
Proof.
  intros U L Al. unfold set_site.
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E).
  rewrite EL. eapply stage_bind; [exact (plain_access rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [apply base_read|]. intros base ->.
  apply Inspect. rewrite subrange_full_64.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry.
    exact (Al d (register_lookup R0 rs) (proj1 (proj1 (proj1 D)))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Lemma decode_plain_site rs pc :
  direct rs -> setup rs -> labels rs -> uint (dest rs) = slot ->
  stage (plain_site (site_mark rs)) (reset rs)
    (__DecodeA64 pc (at_setter 1)) (cons (Name SEE) nil).
Proof.
  intros D S L A. rewrite site_transfer. apply Inspect.
  assert (R:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite R. apply Update. apply serve_plain.
  - unfold user_branch,reset. simplify_regs. exact (proj1 D).
  - unfold labels,reset. simplify_regs. exact L.
  - apply can_store.
    + apply access_ready.
      * unfold direct,user_branch,reset. simplify_regs. exact D.
      * unfold setup,fixed_fields,sp0,reset. simplify_regs. exact S.
    + apply aligned_iff; [lia|]. unfold dest,reset. simplify_regs. fold (dest rs). rewrite A. reflexivity.
Qed.

Theorem store_location l ram rs pc :
  ready_at (site_mark rs) ->
  uint (dest rs) = Image.slot -> uint (register_lookup R0 rs) = Image.message ->
  stage (site_result l ram (site_mark rs)) (reset rs)
    (__DecodeA64 pc (at_setter 1)) (cons (Name SEE) nil).
Proof.
  intros Ready V M.
  assert (F: fields rs).
  { destruct Ready as (F&_).
    unfold fields,direct,user_branch,setup,sp0,fixed_fields,labels,mte_off,site_mark,reset in F.
    revert F. unfold fields,direct,user_branch,setup,sp0,fixed_fields,labels,mte_off.
    simplify_regs. auto. }
  destruct F as (D&S&L&_).
  eapply refine_stage;[exact (decode_plain_site rs pc D S L V)|].
  intros s m (->&d&G&->). split;[reflexivity|]. exists d.
  split;[exact G|]. split;[reflexivity|]. apply total_site;[exact Ready|exact G| |].
  - unfold dest,site_mark,reset. simplify_regs. exact V.
  - unfold site_mark,reset. simplify_regs. exact M.
Qed.
Print Assumptions store_location.
