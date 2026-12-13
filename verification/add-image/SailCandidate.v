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

Definition candidate l x y := with_width (old_call l x y).

Lemma candidate_entry l x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let rs := candidate l x y in
  entry_state rs /\ over rs /\ sp rs = frame l /\ profile 56 rs /\ mte_off rs.
Proof.
  intros X Y O rs.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&SP).
  destruct (change_width _ (idle_entry _ H) (input_profile l x y)) as (E&P).
  split; [exact E|]. split.
  - unfold over,rs,candidate,with_width,old_call,idle,begin_call. simplify_regs.
    now rewrite M,N,(embed _ X),(embed _ Y).
  - split; [|split;[exact P|]].
    + unfold sp,rs,candidate,with_width,old_call,idle,begin_call. simplify_regs. exact SP.
    + unfold mte_off,rs,candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
      simplify_regs. exact core_mte.
Qed.

Lemma candidate_words l x y rs mapping :
  valid l x y -> fields rs -> sp rs = frame l ->
  register_lookup R1 rs = Ox"0000000000000001" ->
  register_lookup R30 rs = Ox"0000000000102A48" ->
  save_contract l mapping (mark_pair 616 rs).
Proof.
  intros L F B X Y.
  destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
  destruct (report_frame _ _ _ (fun _ => 0) L) as (W1&W2&_).
  apply prepare_save;[exact (proj1 (marked_fields _ F))| |].
  - rewrite mark_sp,B. unfold low_at. rewrite word_unsigned,Lo.
    unfold mark_pair,reset. simplify_regs. rewrite X. exact W1.
  - rewrite mark_sp,B. unfold high_at. rewrite word_unsigned,Hi.
    unfold mark_pair,reset. simplify_regs. rewrite Y. exact W2.
Qed.

(* Both words of the decoded save use the strengthened contract.
   Translation success is still an explicit hypothesis of the run. *)
Theorem candidate_save l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\
  forall rs, path rs ->
    fetched rs (at_body 8) /\ checks 56 (mark_pair 616 rs) /\
    forall mapping, save_evidence l mapping rs.
Proof.
  intros L X Y O path.
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&P&M).
  destruct (generic_report _ H V) as (A&B). split; [exact A|].
  intros rs T. destruct (B _ T) as (PC&E&D&Enc&One&Link). rewrite S in E.
  pose proof (path_profile _ _ _ H V P T) as G.
  pose proof (checks_at_save _ _ G (proj1 D)) as Q.
  destruct G as (_&_&Label&C&I).
  destruct (preserved _ _ H V T) as (SP&_).
  assert (SetUp:setup rs) by (split; [exact SP|now split]).
  split; [unfold fetched;rewrite PC;vm_compute;reflexivity|]. split;[exact Q|].
  intro mapping. apply connect_save.
  - destruct (stack_checks _ _ _ L) as (Align&_&_&First&_).
    apply decoded_selected; [|now rewrite E]. split; [exact D|].
    split;[exact SetUp|]. split; [exact Label|now rewrite E].
  - eapply candidate_words;[exact L| |exact E|exact One|exact Link].
    split;[exact D|]. split;[exact SetUp|]. split; [exact Label|].
    exact (mte_preserved _ _ H M V T).
  - exact (proj1 Q).
Qed.
Print Assumptions candidate_entry.
Print Assumptions candidate_words.
Print Assumptions candidate_save.
