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

Lemma status_preserved rs last :
  entry_state rs -> over rs -> overflow_prefix rs last ->
  running_fields rs -> running_fields (clear_guard (mark_pair 616 last)).
Proof.
  intros H O (mid&A&B) S. apply (loaded_prefix _ _ H) in A. subst mid.
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  unfold running_fields,clear_guard,mark_pair,before_push,redirect,at_report,fail_code,back,
    pc_next,restored,marked,reset,clear_branch. simplify_regs.
  unfold selected,after_dir. destruct (ov _);
    unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
    simplify_regs;exact S.
Qed.

Lemma reached_profile l x y rs :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (candidate l x y) rs -> clean_profile (clear_guard (mark_pair 616 rs)).
Proof.
  intros L X Y O T.
  destruct (candidate_save _ _ _ L X Y O) as (_&K).
  destruct (K rs T) as (_&(R&_)&_).
  destruct (candidate_entry l _ _ X Y O) as (H&V&_).
  assert (Next:route_ready (clear_guard (mark_pair 616 rs))).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard.
    simplify_regs. exact R. }
  apply running_profile;[exact Next|].
  apply (status_preserved _ _ H V T).
  unfold candidate,with_width,old_call,idle,begin_call,invoke,running_fields.
  simplify_regs. apply running_fields_start.
Qed.
Print Assumptions reached_profile.
Theorem reached_pair x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let mapping := (fun q : Z => q) in
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    let t := mark_pair 616 rs in let u := clear_guard t in
    forall d, plain_gpr MemOp_STORE d ->
      linked_steps l mapping t ram d u u (saved_ram mapping t ram) /\
      sexec t (save_rest t d) (register_set SP_EL0 (down (sp t)) u) tt.
Proof.
  intros X Y O l mapping path.
  destruct (sample_pair x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T t u d D.
  destruct (two_views x y) as (L&_).
  exact (B rs T d D (profile_checks t d D (reached_profile _ _ _ _ L X Y O T))).
Qed.
Print Assumptions reached_pair.
