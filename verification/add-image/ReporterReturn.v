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
Definition finish_report z last :=
  fragment (ranged ret_writes) (at_body 13) (pc_next (restored_state z)) last.

Lemma final_return z :
  ready_at z -> register_lookup _PC z = Ox"0000000000102B00" ->
  register_lookup __ThisInstrEnc z = __A64 ->
  (exists last, finish_report z last) /\
  forall last, finish_report z last ->
    register_lookup _PC last = Ox"0000000000102A48" /\
    register_lookup R30 last = saved_link /\ register_lookup R1 last = saved_code /\
    sp last = sp (restored_state z) /\ register_lookup R0 last = register_lookup R0 z.
Proof.
  intros ((D&_)&_) P E.
  assert (K:forall last, finish_report z last <->
    last = returned (clear_branch (pc_next (restored_state z)))).
  { intro last. apply final_fragment.
    - unfold ordinary,user_branch,pc_next,restored_state,popped,clear_guard,mark_pair,reset.
      simplify_regs. destruct D as (U&F). split;[exact U|now split].
    - unfold pc_next,restored_state,popped,clear_guard,mark_pair,reset.
      simplify_regs. rewrite P. reflexivity.
    - unfold pc_next,restored_state,popped,clear_guard,mark_pair,reset.
      simplify_regs. exact E. }
  split;[eexists;apply K;reflexivity|].
  intros last H. apply K in H. subst last.
  unfold returned,clear_branch,pc_next,sp,restored_state,popped,clear_guard,mark_pair,reset.
  simplify_regs. now repeat split.
Qed.
Print Assumptions final_return.

Lemma message_after_helper t target z :
  ready_at t -> register_lookup _PC t = Ox"0000000000102AF0" ->
  register_lookup __ThisInstrEnc t = __A64 ->
  materialize (after_save t) target -> returns_to_load target z ->
  uint (register_lookup R0 z) = Image.message.
Proof.
  intros R PC E M B. pose proof (ready_after _ R) as A.
  assert (P:register_lookup _PC (after_save t) = Ox"0000000000102AF4").
  { unfold after_save,pc_next,clear_guard. simplify_regs. rewrite PC. reflexivity. }
  assert (Enc:register_lookup __ThisInstrEnc (after_save t) = __A64).
  { unfold after_save,pc_next,clear_guard. simplify_regs. exact E. }
  pose proof (proj1 (proj1 A)) as D.
  destruct (proj2 (site_address _ D P Enc) _ M) as (Addr&_&Msg&_&LR&_).
  pose proof (proj1 (materialize_iff _ _ D P Enc) M) as Eq.
  assert (L:ready_at (after_location target)).
  { unfold after_location,pc_next,clear_guard. preserve_ready. rewrite Eq. now apply ready_location. }
  assert (TE:register_lookup __ThisInstrEnc target = __A64).
  { rewrite Eq. expand_site. exact Enc. }
  apply helper_fragment in B;[|exact (proj1 (proj1 L))| | |].
  - subst z. unfold linked_back,clear_branch,after_location,pc_next,clear_guard,site_mark,reset.
    simplify_regs. exact Msg.
  - unfold after_location,pc_next,clear_guard,site_mark,reset. simplify_regs. exact LR.
  - unfold after_location,pc_next,clear_guard,site_mark,reset. simplify_regs. rewrite Addr. reflexivity.
  - unfold after_location,pc_next,clear_guard,site_mark,reset. simplify_regs. exact TE.
Qed.
Print Assumptions message_after_helper.

Definition through_report l ram rs s m :=
  let t := mark_pair 616 rs in
  through_reload l ram t s m /\
  forall target, materialize (after_save t) target ->
    forall z, returns_to_load target z ->
      (exists last, finish_report z last) /\
      forall last, finish_report z last -> exit_state rs last.

Theorem sample_report x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_report l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (decoded_reload x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  destruct (two_views x y) as (L&_). fold l in L.
  destruct (candidate_entry l _ _ X Y O) as (Entry&V&Stack&_).
  destruct (proj2 (generic_report _ Entry V) rs T) as (PC&SP&_&Enc&Code&Link).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U z Z.
  destruct (proj2 (proj1 C) target U) as (_&_&_&_&_&_&K).
  destruct (K z Z) as (R&_&_&P&E).
  destruct (final_return z R P E) as (Exist&All).
  split;[exact Exist|]. intros last End.
  destruct (All last End) as (Addr&LR&One&Frame&Msg).
  destruct (proj2 C target U z Z) as (_&Restored&_).
  unfold exit_state. rewrite Addr,LR,One,Frame,Msg,Restored,SP,Stack,Link,Code.
  split;[reflexivity|]. split;[reflexivity|]. split;[reflexivity|]. split;[reflexivity|].
  eapply message_after_helper;[exact (before_location _ _ _ _ L X Y O T)| | |exact U|exact Z];
    unfold mark_pair,reset; simplify_regs; assumption.
Qed.
Print Assumptions sample_report.
