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
Require Import FullAddressProof SailContext.
Require Import TranslateChecked ReadStep SailReceive.
Require Import ReadWord Reload SailOpening.
Require Import ReloadPair DecimalMust DecimalHeapTransfer.

Definition heap_base (indexed:bool) rs :=
  if indexed then sp rs else add_vec (sp rs) (Ox"0000000000000010").
Definition heap_rest (indexed:bool) rs d : M unit :=
  let p := heap_base indexed rs in
  ((single_read (low_at p) d >>= fun x =>
    Mem_read (high_at p) 8 d >>= fun y => returnM (x,y)) >>= fun '(x,y) =>
   returnM (x,y) >>= fun '(a,b) =>
     X_set (if indexed then 29 else 19) 64 a >>
     X_set (if indexed then 30 else 20) 64 b) >>
  (if indexed then returnM (add_vec p (Ox"0000000000000020")) >>= fun ptr => SP_set ptr
   else returnM tt) >>
  read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Definition heap_reloaded (indexed:bool) rs x y :=
  if indexed then register_set SP_EL0 (add_vec (sp rs) (Ox"0000000000000020"))
    (register_set R30 y (register_set R29 x rs))
  else register_set R20 y (register_set R19 x rs).

Definition heap_changes (indexed:bool) :=
  if indexed then [RegisterChange (Name R29);RegisterChange (Name R30);RegisterChange (Name SP_EL0)]
  else [RegisterChange (Name R19);RegisterChange (Name R20)].

Theorem heap_reload indexed rs ram d x y :
  let p := heap_base indexed rs in let t := clear_guard rs in let u := clear_guard t in
  aligned_read t (high_at p) -> AccessDescriptor_acctype d = AccessType_GPR ->
  sp0 u -> register_lookup SPESampleInFlight u = false ->
  reload ram d t x rs (single_read (low_at p) d) (read_trace (low_at p) x) ->
  reload ram d u y t (single_read (high_at p) d) (read_trace (high_at p) y) ->
  reload ram d (heap_reloaded indexed u x y) tt rs (heap_rest indexed rs d)
    (List.app (pair_reads p x y) (heap_changes indexed)).
Proof.
  intros p t u Al D S F Lo Hi. unfold heap_rest,bind0.
  eapply reload_resume4 with (s:=u) (v:=(x,y)).
  - unfold pair_reads. eapply reload_bind;[exact Lo|].
    eapply reload_bind with (es:=read_trace (high_at p) y) (suffix:=nil).
    + eapply reload_reaches;[exact (Al d D)|exact Hi].
    + apply DoneLoad.
  - destruct indexed; apply ChangeLoad;apply ChangeLoad;rewrite !zero_extend_64.
    + apply InspectLoad. unfold sp0 in S. simplify_regs. rewrite S.
      apply ChangeLoad. apply InspectLoad. simplify_regs. rewrite F.
      unfold heap_reloaded,heap_base,sp,u,t,clear_guard. simplify_regs. apply DoneLoad.
    + apply InspectLoad. simplify_regs. rewrite F. apply DoneLoad.
Qed.
Print Assumptions heap_reload.

(* Offset LDP uses SP without writeback. Its tagchecked bit is false.
   The post-index form writes SP and sets the bit. *)
Definition heap_gpr op indexed d :=
  AccessDescriptor_acctype d = AccessType_GPR /\
  AccessDescriptor_el d = EL0 /\
  AccessDescriptor_read d = generic_eq op MemOp_LOAD /\
  AccessDescriptor_write d = generic_eq op MemOp_STORE /\
  AccessDescriptor_tagchecked d = indexed /\
  AccessDescriptor_nontemporal d = false /\
  AccessDescriptor_transactional d = false /\
  AccessDescriptor_ss d <> SS_Realm /\ AccessDescriptor_a32lsmd d = false /\
  AccessDescriptor_tagaccess d = false.

Lemma heap_descriptor rs op indexed : user_branch rs -> labels rs ->
  reads rs (heap_gpr op indexed) (CreateAccDescGPR op false false indexed).
Proof.
  intros U L.
  pose proof (generated_state _ U L) as Sec. pose proof (memory_label _ U L) as MP.
  destruct U as (_&_&_&_&_&_&EL&_). destruct L as (_&F&_).
  assert (A:reads rs (fun d => AccessDescriptor_acctype d = AccessType_GPR /\
                               AccessDescriptor_ss d <> SS_Realm /\
                               AccessDescriptor_a32lsmd d = false /\ AccessDescriptor_tagaccess d = false) (NewAccDesc AccessType_GPR)).
  { unfold NewAccDesc. eapply reads_bind; [apply any_descriptor|]. intros d _.
    apply Lookup. apply Lookup. rewrite EL.
    eapply reads_bind; [exact Sec|]. intros ss V.
    eapply reads_bind; [exact MP|]. intros mp _. apply Returns. destruct d; repeat split; assumption. }
  unfold CreateAccDescGPR. eapply reads_bind; [exact A|]. intros d (T&V&A32&Tag).
  apply Lookup. rewrite F. apply Returns. destruct d. unfold heap_gpr.
  repeat split;assumption.
Qed.


Definition heap_request indexed initial rs (m:Mon unit) :=
  rs = initial /\ exists d, heap_gpr MemOp_LOAD indexed d /\ m = heap_rest indexed rs d.

Lemma heap_first indexed rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs ->
  aligned_read rs (low_at (heap_base indexed rs)) ->
  stage (heap_request indexed rs) rs (frame_transfer false indexed) nil.
Proof.
  intros U L H (_&F) W.
  unfold frame_transfer.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (heap_descriptor rs MemOp_LOAD indexed U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. apply carry. exact (W d (proj1 D)).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions heap_first.

Definition heap_read_words indexed rs ram x y :=
  let p := heap_base indexed rs in let t := clear_guard rs in
  forall d, heap_gpr MemOp_LOAD indexed d ->
    reload ram d t x rs (single_read (low_at p) d) (read_trace (low_at p) x) /\
    reload ram d (clear_guard t) y t (single_read (high_at p) d) (read_trace (high_at p) y).

Theorem heap_load_must indexed rs ram x y :
  let p := heap_base indexed rs in let t := clear_guard rs in let u := clear_guard t in
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs ->
  aligned_read rs (low_at p) -> aligned_read t (high_at p) ->
  sp0 u -> register_lookup SPESampleInFlight u = false ->
  heap_read_words indexed rs ram x y ->
  must (frame_transfer false indexed) rs ram
    (fun last out _ => last = heap_reloaded indexed u x y /\ out = ram).
Proof.
  intros p t u U L H F A B S Flight Words.
  eapply must_stage;[exact (heap_first indexed rs U L H F A)|].
  intros z rest (->&d&D&->). destruct (Words d D) as (Lo&Hi).
  eapply must_load;[exact (heap_reload indexed rs ram d x y B (proj1 D) S Flight Lo Hi)|].
  split;reflexivity.
Qed.
Print Assumptions heap_load_must.
