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
Require Import DerivedPair CheckedWitness.

Definition clean_checks t d :=
  let p := down (sp t) in
  let check a := reads (clear_guard t) (clean_fault d) (AArch64_CheckDebug a d 8) in
  check (low_at p) /\ check (high_at p).

Lemma sample_translations x y rs d :
  I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (candidate (sample_layout x y) x y) rs ->
  let t := mark_pair 616 rs in
  plain_gpr MemOp_STORE d -> clean_checks t d ->
  guard_translations (fun q => q) t d.
Proof.
  intros X Y O T t D (DL&DH).
  destruct (sample_walks _ _ X Y O) as (_&K).
  destruct (K _ T d D) as (Lo&Hi).
  destruct (candidate_entry (sample_layout x y) _ _ X Y O) as (H&V&S&_).
  destruct (generic_report _ H V) as (_&R).
  destruct (R _ T) as (_&E&_).
  assert (P:sp t = frame (sample_layout x y)) by (unfold t;now rewrite mark_sp,E,S).
  split.
  - apply checked_witness; [exact Lo|rewrite P;exact (proj1 (sample_identity x y))|exact DL].
  - pose proof (checked_witness (clear_guard t) (high_at (down (sp t))) d Hi) as High.
    rewrite clear_twice in High. apply High;[rewrite P;exact (proj2 (sample_identity x y))|exact DH].
Qed.
Print Assumptions sample_translations.
Lemma marked_save_fields rs : fields rs -> fields (mark_pair 616 rs).
Proof.
  intro F. unfold fields,direct,user_branch,setup,fixed_fields,sp0,labels,mte_off,
    mark_pair,reset. simplify_regs. exact F.
Qed.
Theorem sample_pair x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let mapping := (fun q : Z => q) in
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    let t := mark_pair 616 rs in let u := clear_guard t in
    forall d, plain_gpr MemOp_STORE d -> clean_checks t d ->
      linked_steps l mapping t ram d u u (saved_ram mapping t ram) /\
      sexec t (save_rest t d) (register_set SP_EL0 (down (sp t)) u) tt.
Proof.
  intros X Y O l mapping path. destruct (two_views x y) as (L&_). fold l in L.
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&P&M).
  destruct (generic_report _ H V) as (A&B). split; [exact A|].
  intros rs T t u d D G. destruct (B _ T) as (_&E&Direct&_&One&Link).
  destruct (path_profile _ _ _ H V P T) as (_&_&Label&C&I).
  destruct (preserved _ _ H V T) as (SP&_).
  assert (F:fields rs).
  { split;[exact Direct|]. split;[split;[exact SP|now split]|].
    split;[exact Label|exact (mte_preserved _ _ H M V T)]. }
  destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
  destruct (report_frame _ _ _ ram L) as (W1&W2&_).
  apply derived_pair; [exact (marked_save_fields _ F)|exact (proj1 (proj1 (proj1 D)))| | |exact (sample_translations _ _ _ _ X Y O T D G)].
  - unfold t. rewrite mark_sp,E,S. unfold low_at. rewrite word_unsigned,Lo.
    unfold mark_pair,reset. simplify_regs. rewrite One. exact W1.
  - unfold t. rewrite mark_sp,E,S. unfold high_at. rewrite word_unsigned,Hi.
    unfold mark_pair,reset. simplify_regs. rewrite Link. exact W2.
Qed.
Print Assumptions sample_pair.
