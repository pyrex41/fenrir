(* Compiler verification of two stack spills, the location cell and two
   reloads. Descriptors are still inputs. The residual computations can
   still signal faults. No claim about a booted machine follows here. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailNext SailInvoke SailOverflow SailJoin SailProgram SailSpill
  SailSite SailLocation SailReporter SailReadOnly SailPrefix SailSingle
  SailAlign SailProfile SailStack SailStackPath SailOpening SailSuccess SailLinkReturn.
Import Defs.
Open Scope Z.

Definition access_ok rs :=
  fixed_fields rs /\
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) /\
  exact_writes rs profile_tail nil.

Definition aligned_write rs p :=
  forall d v, AccessDescriptor_acctype d = AccessType_GPR ->
    reaches rs (single_write p d v) (Mem_set p 8 d v).

Definition aligned_read rs p :=
  forall d, AccessDescriptor_acctype d = AccessType_GPR ->
    reaches rs (single_read p d) (Mem_read p 8 d).

Lemma can_store rs p : access_ok rs -> IsAligned__1 p 8 = true -> aligned_write rs p.
Proof.
  intros ((B&F)&E&_) A d v D. apply write_dispatch;assumption.
Qed.

Lemma can_load rs p : access_ok rs -> IsAligned__1 p 8 = true -> aligned_read rs p.
Proof.
  intros ((B&F)&_) A d D. apply read_dispatch;assumption.
Qed.

Lemma access_ready rs : direct rs -> setup rs -> access_ok rs.
Proof.
  intros (U&_) (_&Fields&Idle). split; [exact Fields|]. split.
  - destruct Fields as (B&_). rewrite <- B. apply byte_order. exact U.
  - now apply idle_writes.
Qed.

Definition target rs := at_store (saved rs).
Definition address rs := add_vec (register_lookup R1 (target rs)) (Ox"0000000000000058").
Definition five_accesses rs :=
  let p := down (sp rs) in let r := reload_state rs in
  access_ok rs /\ access_ok (target rs) /\ access_ok r /\
  sp r = p /\ uint (address rs) = slot /\
  aligned_write rs (add_vec_int p 0) /\ aligned_write rs (add_vec_int p 8) /\
  aligned_write (target rs) (address rs) /\
  aligned_read r (add_vec_int (sp r) 0) /\ aligned_read r (add_vec_int (sp r) 8).

Lemma five_ready rs : direct rs -> setup rs ->
  IsAligned__1 (add_vec_int (down (sp rs)) 0) 8 = true ->
  IsAligned__1 (add_vec_int (down (sp rs)) 8) 8 = true ->
  five_accesses rs.
Proof.
  intros D C A B.
  assert (R:access_ok rs) by (now apply access_ready).
  assert (T:access_ok (target rs)).
  { apply access_ready; unfold target,saved.
    - unfold direct,SailTarget.user_branch. expand_site. exact D.
    - unfold setup,fixed_fields,SailTrap.sp0. expand_site. exact C. }
  assert (L:access_ok (reload_state rs)).
  { apply access_ready; [|now apply at_reload].
    unfold direct,SailTarget.user_branch,reload_state,saved,linked_back.
    expand_site. exact D. }
  assert (P:sp (reload_state rs) = down (sp rs)).
  { unfold sp,reload_state,saved,linked_back. expand_site. reflexivity. }
  assert (G:uint (address rs) = slot).
  { unfold address,target. expand_site. reflexivity. }
  unfold five_accesses. cbv zeta. rewrite P.
  split; [exact R|]. split; [exact T|]. split; [exact L|]. split; [reflexivity|].
  split; [exact G|]. split; [now apply can_store|]. split; [now apply can_store|].
  split.
  - apply can_store; [exact T|]. apply aligned_iff; [lia|]. rewrite G. reflexivity.
  - split;now apply can_load.
Qed.
Print Assumptions can_store.
Print Assumptions can_load.
Print Assumptions access_ready.
Print Assumptions five_ready.

Definition begin_call l x y :=
  invoke (SailJoin.word x) (SailJoin.word y) (frame l).

Theorem default_sample l x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (begin_call l x y) in
  (exists rs, path rs) /\
  forall rs, path rs ->
    exact_writes rs profile_tail
      (cons (Name SPESampleClass) (cons (Name SPESampleSubclass)
        (cons (Name SPESampleSubclassValid) nil))).
Proof.
  intros X Y O path.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&A&B&_).
  assert (V:over (begin_call l x y)).
  { unfold over,begin_call. now rewrite A,B,(embed _ X),(embed _ Y). }
  split; [exact (proj1 (generic_report _ H V))|].
  intros rs T. apply sample_writes. destruct (preserved _ _ H V T) as (_&_&R).
  rewrite R. exact (proj2 (invoke_defaults _ _ _)).
Qed.

Theorem prepared l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (idle (begin_call l x y)) in
  (exists rs, path rs) /\
  forall rs, path rs -> inputs_ok rs /\ inputs_ok (reload_state rs) /\ five_accesses rs.
Proof.
  intros L X Y O path.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&A&B&_).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (begin_call l x y))).
  { unfold over,idle,begin_call. simplify_regs. now rewrite A,B,(embed _ X),(embed _ Y). }
  destruct (generic_report _ I V) as (E&All).
  split; [exact E|]. intros rs T.
  destruct (reporter_stack _ _ _ _ L X Y O T) as (Save&Load&_&Low&High).
  split; [exact Save|]. split; [exact Load|].
  destruct (All _ T) as (_&_&D&_).
  apply five_ready;try assumption.
  destruct (preserved _ _ I V T) as (SP&Keep&Sample).
  split; [exact SP|]. split.
  - apply Keep. unfold fixed_fields,idle. simplify_regs. exact (proj1 (invoke_defaults _ _ _)).
  - rewrite Sample. unfold idle. simplify_regs. reflexivity.
Qed.
Print Assumptions default_sample.
Print Assumptions prepared.
