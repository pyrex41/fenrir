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
Require Import SaveToSite SailRange SailWalkFull SailStore.
Require Import SiteWalk.
Ltac expand_ready :=
  unfold ready_at,fields,direct,setup,sp0,fixed_fields,route_ready,labels,mte_off,
    user_branch,translation_fields,running_fields,width.

(* Infer and reuse a preservation lemma for each distinct update. *)
Ltac preserve_ready :=
  repeat lazymatch goal with
  | |- ready_at (register_set ?reg ?value ?prior) =>
    first [match goal with
           | H : forall r v, ready_at r -> ready_at (register_set reg v r) |- _ =>
               apply (H prior value)
           end
          | let H := fresh "Keep" in
            assert (H:forall r v, ready_at r -> ready_at (register_set reg v r))
              by (intros r v Prev; expand_ready; simplify_regs; exact Prev);
            apply (H prior value)]
  end.

Lemma ready_after t : ready_at t -> ready_at (after_save t).
Proof.
  intro R. unfold after_save,pc_next,clear_guard. preserve_ready. exact R.
Qed.

Lemma ready_location rs : ready_at rs -> ready_at (site_mark (at_store rs)).
Proof.
  intro R. unfold site_mark,at_store,helper,label,src,pc_next,called,page0,page1,label0,
    reset,clear_branch. preserve_ready. exact R.
Qed.

Lemma before_location l x y rs :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (candidate l x y) rs -> ready_at (mark_pair 616 rs).
Proof.
  intros L X Y O T.
  destruct (candidate_save _ _ _ L X Y O) as (_&K).
  destruct (K rs T) as (_&(R&W&_)&_).
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&P&M).
  destruct (generic_report _ H V) as (_&B).
  destruct (B rs T) as (_&_&Direct&_).
  destruct (path_profile _ _ _ H V P T) as (_&_&Label&C&I).
  destruct (preserved _ _ H V T) as (SP&_).
  split.
  - apply marked_save_fields. split;[exact Direct|].
    split;[split;[exact SP|now split]|]. split;[exact Label|exact (mte_preserved _ _ H M V T)].
  - split;[exact R|]. split.
    + pose proof (status_preserved _ _ H V T) as Z.
      replace (running_fields (mark_pair 616 rs)) with (running_fields (clear_guard (mark_pair 616 rs))) by (unfold running_fields,clear_guard; simplify_regs; reflexivity).
      apply Z. unfold candidate,with_width,old_call,idle,begin_call,invoke,running_fields.
      simplify_regs. apply running_fields_start.
    + split;[exact W|]. rewrite (same_features _ _ H V T).
      unfold candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
      simplify_regs. reflexivity.
Qed.
Print Assumptions before_location.
