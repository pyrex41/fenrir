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
Require Import FullAddressProof SailSize.

Theorem sample_walks x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs,path rs ->
  let t := mark_pair 616 rs in let p := down (sp t) in
  forall d, plain_gpr MemOp_STORE d ->
    walk_ready t (low_at p) d /\ walk_ready (clear_guard t) (high_at p) d.
Proof.
  intros X Y O l path. destruct (two_views x y) as (L&_).
  assert (N:0 <= spill l) by (vm_compute;discriminate).
  assert (B:spill l + 16 <= 2^55) by (vm_compute;discriminate).
  destruct (candidate_save _ _ _ L X Y O) as (A&K).
  split;[exact A|]. intros rs T t p d D.
  destruct (K rs T) as (_&(Route&W&_)&_).
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&_).
  destruct (generic_report _ H V) as (_&R).
  destruct (R _ T) as (_&E&_).
  assert (Q:route_ready (clear_guard t)).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard,t.
    simplify_regs. exact Route. }
  assert (F:register_lookup FeatureImpl (clear_guard t) = register_lookup FeatureImpl core).
  { unfold clear_guard,t. simplify_regs. rewrite (same_features _ _ H V T).
    unfold candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
    simplify_regs. reflexivity. }
  assert (WW:width (clear_guard t) = 56).
  { unfold width,clear_guard. simplify_regs. exact W. }
  assert (P:sp t = frame l) by (unfold t;now rewrite mark_sp,E,S).
  destruct (candidate_granules _ _ _ L N B X Y O) as (_&Gr).
  split.
  - split;[exact (proj1 (Gr rs T (AccessDescriptor_ss d)))|].
    split;[exact Route|]. split;[exact W|]. split;[exact D|].
    unfold p. rewrite P. split;[exact (proj1 (sample_stable x y))|].
    intros b k z. exact (proj1 (sample_size x y b k z)).
  - unfold p. rewrite P. split.
    + destruct Q as (G&J&C&_).
      exact (proj2 (spill_parameters _ _ _ _ (AccessDescriptor_ss d) L N B C F G J)).
    + split;[exact Q|]. split;[exact WW|]. split;[exact D|].
      split;[exact (proj2 (sample_stable x y))|].
      intros b k z. exact (proj2 (sample_size x y b k z)).
Qed.
Print Assumptions sample_walks.

Theorem sample_full x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (candidate (sample_layout x y) x y) in
  (exists rs,path rs) /\ forall rs,path rs ->
  let t := mark_pair 616 rs in let p := down (sp t) in
  forall d, plain_gpr MemOp_STORE d ->
    let done s v := stage (returned_address s v) s (AArch64_FullTranslate v d true)
      (cons (Name InGuardedPage) nil) in
    done t (low_at p) /\ done (clear_guard t) (high_at p).
Proof.
  intros X Y O path. destruct (sample_walks _ _ X Y O) as (A&K).
  split;[exact A|]. intros rs T t p d D done.
  destruct (K rs T d D) as (Lo&Hi). split; apply (full_address MemOp_STORE); assumption.
Qed.
Print Assumptions sample_full.
