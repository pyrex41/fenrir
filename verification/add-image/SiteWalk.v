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
From Coq Require Import Lia.

Definition ready_at rs :=
  fields rs /\ route_ready rs /\ running_fields rs /\ width rs = 56 /\
  register_lookup FeatureImpl rs = register_lookup FeatureImpl core.

Lemma ready_clear rs : ready_at rs -> ready_at (clear_guard rs).
Proof.
  unfold ready_at,fields,direct,setup,sp0,fixed_fields,route_ready,labels,mte_off,
    user_branch,translation_fields,running_fields,width,clear_guard.
  intro H. simplify_regs. exact H.
Qed.

Lemma site_constant (v:mword 64) : uint v = Image.slot ->
  v = Ox"0000000000108058".
Proof.
  intro E. apply stdpp.bitvector.definitions.bv_eq.
  rewrite word_unsigned in E. rewrite E. vm_compute. reflexivity.
Qed.

Lemma slot_facts (v:mword 64) : uint v = Image.slot ->
  AArch64_GetVARange v = VARange_LOWER /\ stable_tag v /\ identity_ok v /\
  forall b k t, is_zero_subrange v (AArch64_AddrTop b k t) 56 = true.
Proof.
  intro E. rewrite (site_constant v E).
  split;[vm_compute;reflexivity|]. split;[split;vm_compute;reflexivity|].
  split.
  - unfold identity_ok. split; try apply covers_self; vm_compute;
      first [reflexivity|discriminate].
  - intros b k t. unfold AArch64_AddrTop.
    repeat match goal with |- context [if ?c then _ else _] => destruct c end;
      vm_compute;reflexivity.
Qed.

Lemma slot_walk rs d (v:mword 64) : ready_at rs -> plain_gpr MemOp_STORE d ->
  uint v = Image.slot -> walk_ready rs v d.
Proof.
  intros (_&R&_&W&F) D E.
  destruct (slot_facts _ E) as (A&T&_&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&L&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U L)].
Qed.
Print Assumptions slot_facts.
Print Assumptions slot_walk.
