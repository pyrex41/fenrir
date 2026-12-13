(* General-purpose register descriptors at the three operations in
   Fenrir's checked addition reporter. No memory replies are assumed. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC BuriArm.BuriArmSeq.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailSpill SailLocation SailLinkReturn SailJoin SailProgram SailReporter SailWitness
  SailReadOnly SailPrefix SailSingle SailStackPath SailAccess SailDescriptor SailLabels.
Import Defs.
Open Scope Z.

Lemma strengthen A rs (m:Mon A) P (Q:A -> Prop) :
  reads rs P m -> (forall a,P a -> Q a) -> reads rs Q m.
Proof.
  intros R L. induction R; [apply Returns;auto|now apply Lookup|now apply Select].
Qed.

Definition create op :=
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR op false (neq_vec (ProcState_EL ps) EL0) true.

Lemma create_ok rs op : user_branch rs -> labels rs ->
  reads rs (descriptor_ok op) (create op).
Proof.
  intros U L. unfold create. apply Lookup.
  assert (E: ProcState_EL (register_lookup PSTATE rs) = EL0).
  { destruct U as (_&_&_&_&_&_&E&_). exact E. }
  rewrite E. exact (descriptor _ _ U L).
Qed.

Definition write_at rs p :=
  forall v:mword 64, reads rs
    (fun d => descriptor_ok MemOp_STORE d /\
      reaches rs (single_write p d v) (Mem_set p 8 d v))
    (create MemOp_STORE).

Definition read_at rs p :=
  reads rs (fun d => descriptor_ok MemOp_LOAD d /\
     reaches rs (single_read p d) (Mem_read p 8 d))
    (create MemOp_LOAD).

Lemma writer rs p : user_branch rs -> labels rs -> aligned_write rs p -> write_at rs p.
Proof.
  intros U L A v. eapply strengthen; [exact (create_ok rs MemOp_STORE U L)|].
  intros d D. split; [exact D|]. apply A. exact (proj1 D).
Qed.

Lemma reader rs p : user_branch rs -> labels rs -> aligned_read rs p -> read_at rs p.
Proof.
  intros U L A. eapply strengthen; [exact (create_ok rs MemOp_LOAD U L)|].
  intros d D. split; [exact D|]. apply A. exact (proj1 D).
Qed.

Lemma labels_preserved rs last :
  entry_state rs -> labels rs -> over rs -> overflow_prefix rs last -> labels last.
Proof.
  intros H L O (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  unfold labels,before_push,redirect,at_report,fail_code,back,pc_next,restored,
    marked,reset,clear_branch. simplify_regs.
  unfold selected,after_dir. destruct (ov _);
    unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
    simplify_regs;exact L.
Qed.

Definition descriptors rs :=
  let p := down (sp rs) in let r := reload_state rs in
  write_at rs (add_vec_int p 0) /\ write_at rs (add_vec_int p 8) /\
  write_at (target rs) (address rs) /\
  read_at r (add_vec_int (sp r) 0) /\ read_at r (add_vec_int (sp r) 8).

Theorem five_descriptors rs :
  user_branch rs -> labels rs -> five_accesses rs -> descriptors rs.
Proof.
  intros U L (_&_&_&_&_&A&B&C&D&E).
  assert (T:user_branch (target rs) /\ labels (target rs)).
  { unfold target,user_branch,labels,saved. expand_site. now split. }
  assert (R:user_branch (reload_state rs) /\ labels (reload_state rs)).
  { unfold reload_state,user_branch,labels,saved,linked_back. expand_site. now split. }
  destruct T as (TU&TL). destruct R as (RU&RL).
  split; [now apply writer|]. split; [now apply writer|].
  split; [now apply writer|]. split;now apply reader.
Qed.

Theorem checked_descriptors l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (idle (begin_call l x y)) in
  (exists rs,path rs) /\
  forall rs,path rs -> inputs_ok rs /\ inputs_ok (reload_state rs) /\ descriptors rs.
Proof.
  intros L X Y O path.
  destruct (prepared _ _ _ L X Y O) as (SomePath&All).
  split; [exact SomePath|]. intros rs T. destruct (All _ T) as (A&B&C).
  split; [exact A|]. split; [exact B|].
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&_).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (begin_call l x y))).
  { unfold over,idle,begin_call. simplify_regs. now rewrite M,N,(embed _ X),(embed _ Y). }
  destruct (proj2 (generic_report _ I V) rs T) as (_&_&(U&G)&_).
  apply five_descriptors;try assumption.
  eapply labels_preserved; [exact I| |exact V|exact T].
  unfold labels,idle,invoke,start,inputs. simplify_regs. exact core_labels.
Qed.
Print Assumptions strengthen.
Print Assumptions create_ok.
Print Assumptions writer.
Print Assumptions reader.
Print Assumptions labels_preserved.
Print Assumptions five_descriptors.
Print Assumptions checked_descriptors.
