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

Lemma same_features rs last :
  entry_state rs -> over rs -> overflow_prefix rs last ->
  register_lookup FeatureImpl (mark_pair 616 last) = register_lookup FeatureImpl rs.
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

Definition save_granules rs :=
  let t := mark_pair 616 rs in let p := down (sp t) in
  forall ss,
    let granule a := reads t (fun w => S1TTWParams_tgx w = TGx_4KB)
      (AArch64_GetS1TTWParams Regime_EL10 ss a) in
    granule (low_at p) /\ granule (high_at p).

Theorem candidate_granules l x y :
  valid l x y -> 0 <= spill l -> spill l + 16 <= 2^55 ->
  I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs,path rs -> save_granules rs.
Proof.
  intros L N B X Y O path.
  destruct (candidate_save _ _ _ L X Y O) as (A&K).
  split;[exact A|]. intros rs T.
  destruct (K rs T) as (_&((U&Lab&Tr&_)&_)&_).
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&_).
  destruct (generic_report _ H V) as (_&R).
  destruct (R _ T) as (_&E&_).
  unfold save_granules. rewrite mark_sp,E,S. intro ss.
  apply (spill_parameters _ _ _ _ ss L N B Tr); [|exact U|exact Lab].
  rewrite (same_features _ _ H V T).
  unfold candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
  simplify_regs. reflexivity.
Qed.
Print Assumptions same_features.
Print Assumptions candidate_granules.
