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
Definition accounted l ram t s m :=
  let u := clear_guard t in let id := (fun q : Z => q) in
  s = t /\ exists d, plain_gpr MemOp_STORE d /\ m = save_rest t d /\
    total l id d (register_set SP_EL0 (down (sp t)) u) (saved_ram id t ram)
      tt t ram m (pair_effects t).

Theorem all_sample x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (accounted l ram (mark_pair 616 rs)) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (two_views x y) as (L&_). fold l in L.
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&P&M).
  destruct (generic_report _ H V) as (A&B). split;[exact A|].
  intros rs T. destruct (B _ T) as (PC&E&Direct&Enc&One&Link).
  destruct (path_profile _ _ _ H V P T) as (_&_&Label&C&I).
  destruct (preserved _ _ H V T) as (SP&_).
  assert (SetUp:setup rs) by (split;[exact SP|now split]).
  assert (F:fields rs).
  { split;[exact Direct|]. split;[exact SetUp|].
    split;[exact Label|exact (mte_preserved _ _ H M V T)]. }
  assert (Decode:routed_plain_save rs).
  { destruct (stack_checks _ _ _ L) as (Align&_&_&First&_).
    apply decoded_plain;[|now rewrite E,S]. split;[exact Direct|].
    split;[exact SetUp|]. split;[exact Label|now rewrite E,S]. }
  split;[unfold fetched;rewrite PC;vm_compute;reflexivity|].
  eapply refine_stage;[exact Decode|].
  intros s m (->&d&D&->). split;[reflexivity|]. exists d.
  split;[exact D|]. split;[reflexivity|].
  destruct (sample_walks _ _ X Y O) as (_&K).
  destruct (K rs T d D) as (LoWalk&HiWalk).
  destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
  destruct (report_frame _ _ _ ram L) as (W1&W2&_).
  apply all_words;[exact (marked_save_fields _ F)|exact D| | |exact LoWalk|exact HiWalk| | |].
  - rewrite mark_sp,E,S. unfold low_at. rewrite word_unsigned,Lo.
    unfold mark_pair,reset. simplify_regs. rewrite One. exact W1.
  - rewrite mark_sp,E,S. unfold high_at. rewrite word_unsigned,Hi.
    unfold mark_pair,reset. simplify_regs. rewrite Link. exact W2.
  - rewrite mark_sp,E,S. exact (proj1 (sample_identity x y)).
  - rewrite mark_sp,E,S. exact (proj2 (sample_identity x y)).
  - exact (profile_checks _ d D (reached_profile _ _ _ _ L X Y O T)).
Qed.
Print Assumptions all_sample.
