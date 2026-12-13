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

(* Continue past the guard write. Keep the actual residual computation. *)
Definition awaiting_address (m:Mon (FaultRecord * AddressDescriptor)) :=
  exists k, m = wrapped (undefined_FullAddress tt >>= k).

Definition guard_step rs p d f :=
  stage (fun t m => t = clear_guard rs /\ awaiting_address m)
    rs (disabled f p d) (cons (Name InGuardedPage) nil).

Lemma lookup_guard rs p d f :
  reads rs (fun w => S1TTWParams_tgx w = TGx_4KB)
    (AArch64_GetS1TTWParams Regime_EL10 (AccessDescriptor_ss d) p) ->
  guard_step rs p d f.
Proof.
  intro R. unfold guard_step,disabled,AArch64_S1DisabledOutput.
  eapply wrapped_bind;[apply any_address|]. intros a _.
  eapply wrapped_bind;[exact R|]. intros w _.
  apply Update. apply Stop. split;[reflexivity|].
  unfold awaiting_address. eexists. reflexivity.
Qed.

Definition both_guards rs :=
  let t := mark_pair 616 rs in let p := down (sp t) in
  forall d f, guard_step t (low_at p) d f /\ guard_step t (high_at p) d f.

Theorem sample_guards x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in
  let path := overflow_prefix (candidate l x y) in
  valid l x y /\ report_map (fun q => q) l /\
  (exists rs,path rs) /\ forall rs,path rs -> both_guards rs.
Proof.
  intros X Y O l path.
  destruct (two_views x y) as (L&M&_).
  assert (N:0 <= spill l) by (vm_compute;discriminate).
  assert (B:spill l + 16 <= 2^55) by (vm_compute;discriminate).
  destruct (candidate_granules l x y L N B X Y O) as (A&R).
  split;[exact L|]. split;[exact M|]. split;[exact A|].
  intros rs T d f. destruct (R rs T (AccessDescriptor_ss d)) as (Lo&Hi).
  split;apply lookup_guard;assumption.
Qed.
Print Assumptions lookup_guard.
Print Assumptions sample_guards.
