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
From Coq Require Import FunctionalExtensionality.
Require Import SailWalkGuard.

(* Compute the second lookup with the updated guard bit. *)
Theorem high_after_guard l x y rs :
  valid l x y -> 0 <= spill l -> spill l + 16 <= 2^55 ->
  I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (candidate l x y) rs ->
  let t := mark_pair 616 rs in
  forall d f, guard_step (clear_guard t) (high_at (down (sp t))) d f.
Proof.
  intros L N B X Y O T t d f.
  destruct (candidate_save _ _ _ L X Y O) as (_&K).
  destruct (K rs T) as (_&((U&Lab&Tr&I)&_)&_).
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&_).
  destruct (generic_report _ H V) as (_&R).
  destruct (R _ T) as (_&E&_).
  assert (Q:route_ready (clear_guard t)).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard,t.
    simplify_regs. split;[exact U|]. split;[exact Lab|now split]. }
  assert (F:register_lookup FeatureImpl (clear_guard t) = register_lookup FeatureImpl core).
  { unfold clear_guard,t. simplify_regs. rewrite (same_features _ _ H V T).
    unfold candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
    simplify_regs. reflexivity. }
  destruct Q as (G&J&C&_). apply lookup_guard.
  assert (P:sp t = frame l) by (unfold t;now rewrite mark_sp,E,S).
  rewrite P. exact (proj2 (spill_parameters _ _ _ _ (AccessDescriptor_ss d) L N B C F G J)).
Qed.
Print Assumptions high_after_guard.
