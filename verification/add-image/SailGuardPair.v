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
Require Import SailSequential SailPostState SailBacking.

Lemma cleared_fields rs : fields rs -> fields (clear_guard rs).
Proof.
  intro F. unfold fields,direct,user_branch,setup,fixed_fields,sp0,labels,mte_off,
    clear_guard. simplify_regs. exact F.
Qed.

Definition guard_translations mapping rs d :=
  let t := clear_guard rs in let p := down (sp rs) in
  translates_to mapping rs (low_at p) d t /\
  translates_to mapping t (high_at p) d t.

Theorem guard_pair l mapping rs ram d :
  fields rs -> AccessDescriptor_acctype d = AccessType_GPR ->
  word_ok l (uint (low_at (down (sp rs)))) (uint (register_lookup R1 rs)) ->
  word_ok l (uint (high_at (down (sp rs)))) (uint (register_lookup R30 rs)) ->
  guard_translations mapping rs d ->
  let t := clear_guard rs in
  linked_steps l mapping rs ram d t t (saved_ram mapping rs ram) /\
  sexec rs (save_rest rs d) (register_set SP_EL0 (down (sp rs)) t) tt.
Proof.
  intros F D W1 W2 (T1&T2) t.
  destruct (valid_fields _ F) as (_&P&_).
  destruct (valid_fields _ (cleared_fields _ F)) as (SP&P'&Q&A).
  assert (Steps:linked_steps l mapping rs ram d t t (saved_ram mapping rs ram)).
  { eexists. split.
    - eapply step_word; [exact P|exact Q|exact (aligned_word _ _ _ W1)|exact W1|exact T1].
    - eapply step_word; [exact P'|exact Q|exact (aligned_word _ _ _ W2)|exact W2|exact T2]. }
  split;[exact Steps|]. eapply linked_run; [exact Steps| |exact D|exact SP|exact (proj2 (proj2 Q))].
  apply can_store; [exact A|exact (aligned_word _ _ _ W2)].
Qed.
Print Assumptions cleared_fields.
Print Assumptions guard_pair.

Lemma marked_save_fields rs : fields rs -> fields (mark_pair 616 rs).
Proof.
  intro F. unfold fields,direct,user_branch,setup,fixed_fields,sp0,labels,mte_off,
    mark_pair,reset. simplify_regs. exact F.
Qed.

Theorem candidate_pair l x y mapping ram :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    let t := mark_pair 616 rs in let u := clear_guard t in
    forall d, issued MemOp_STORE d -> guard_translations mapping t d ->
      linked_steps l mapping t ram d u u (saved_ram mapping t ram) /\
      sexec t (save_rest t d) (register_set SP_EL0 (down (sp t)) u) tt.
Proof.
  intros L X Y O path.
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
  apply guard_pair; [exact (marked_save_fields _ F)|exact (proj1 (proj1 D))| | |exact G].
  - unfold t. rewrite mark_sp,E,S. unfold low_at. rewrite word_unsigned,Lo.
    unfold mark_pair,reset. simplify_regs. rewrite One. exact W1.
  - unfold t. rewrite mark_sp,E,S. unfold high_at. rewrite word_unsigned,Hi.
    unfold mark_pair,reset. simplify_regs. rewrite Link. exact W2.
Qed.
Print Assumptions marked_save_fields.
Print Assumptions candidate_pair.
