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

Lemma clear_same rs :
  register_lookup InGuardedPage rs = false -> clear_guard rs = rs.
Proof.
  destruct rs. intro G. unfold clear_guard,register_set. cbn.
  f_equal. apply functional_extensionality. intro r.
  destruct (register_bool_beq r InGuardedPage) eqn:E; [|reflexivity].
  apply register_bool_beq_iff in E. subst r. symmetry. exact G.
Qed.

Lemma core_guard : register_lookup InGuardedPage core = true.
Proof. vm_compute. reflexivity. Qed.
Print Assumptions clear_same.
Print Assumptions core_guard.
Lemma same_guard rs last :
  entry_state rs -> over rs -> overflow_prefix rs last ->
  register_lookup InGuardedPage (mark_pair 616 last) = register_lookup InGuardedPage rs.
Proof.
  intros H O (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  unfold mark_pair,before_push,redirect,at_report,fail_code,back,pc_next,restored,
    marked,reset,clear_branch. simplify_regs.
  unfold selected,after_dir. destruct (ov _);
    unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
    simplify_regs;reflexivity.
Qed.

Lemma candidate_guard l x y rs :
  I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (candidate l x y) rs ->
  register_lookup InGuardedPage (mark_pair 616 rs) = true.
Proof.
  intros X Y O T. destruct (candidate_entry l _ _ X Y O) as (H&V&_).
  rewrite (same_guard _ _ H V T).
  unfold candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
  simplify_regs. exact core_guard.
Qed.

Lemma clear_twice rs : clear_guard (clear_guard rs) = clear_guard rs.
Proof. apply clear_same. unfold clear_guard. now rewrite register_lookup_set. Qed.

Theorem guard_changes x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (candidate (sample_layout x y) x y) in
  (exists rs,path rs) /\ forall rs,path rs ->
  let t := mark_pair 616 rs in
  clear_guard t <> t /\ clear_guard (clear_guard t) = clear_guard t /\ both_guards rs.
Proof.
  intros X Y O path. destruct (sample_guards _ _ X Y O) as (_&_&A&B).
  split;[exact A|]. intros rs T t. split.
  - intro E. pose proof (candidate_guard _ _ _ _ X Y O T) as G.
    change (register_lookup InGuardedPage t = true) in G.
    rewrite <- E in G. unfold clear_guard in G. rewrite register_lookup_set in G.
    discriminate.
  - split;[apply clear_twice|exact (B rs T)].
Qed.
Print Assumptions same_guard.
Print Assumptions candidate_guard.
Print Assumptions clear_twice.
Print Assumptions guard_changes.
