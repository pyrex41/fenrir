Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailCall SailDecode SailArithmetic SailTarget SailNext SailRetry SailHandler SailCycle
  SailGuarded SailOpening SailWitness SailFetch SailReturnPath SailSuccess.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition entry_state rs :=
  live rs /\ ordinary rs /\
  register_lookup _PC rs = Ox"0000000000102AD0" /\
  register_lookup __ThisInstrEnc rs = __A64 /\ register_lookup __BranchTaken rs = false /\
  eq_vec (ProcState_SP (register_lookup PSTATE rs)) ('b"0") = true.

Definition invoke x y sp := register_set R30 (Ox"0000000000102A48") (start x y sp).
Lemma entry_possible x y sp :
  entry_state (invoke x y sp) /\ register_lookup R1 (invoke x y sp) = x /\
  register_lookup R0 (invoke x y sp) = y /\ register_lookup SP_EL0 (invoke x y sp) = sp.
Proof.
  split.
  - unfold entry_state,invoke. split.
    + unfold live. simplify_regs. apply running_start.
    + split.
      * unfold ordinary,user_branch,start,inputs. simplify_regs.
        split; [exact core_el0|]. vm_compute. split; reflexivity.
      * unfold start,inputs. simplify_regs. repeat split.
  - unfold invoke,start,inputs. simplify_regs. repeat split.
Qed.

Lemma save rs s : entry_state rs -> (first rs s <-> s = next rs).
Proof.
  intros (_&_&_&Enc&BT&SP).
  assert (G:Z.ltb (register_lookup SEE (reset rs)) 18 = true)
    by (unfold reset;simplify_regs;reflexivity).
  assert (S:eq_vec (ProcState_SP (register_lookup PSTATE (reset rs))) ('b"0") = true)
    by (unfold reset;simplify_regs;exact SP).
  assert (E:register_lookup __ThisInstrEnc (snapped (reset rs)) = __A64)
    by (unfold snapped,reset;simplify_regs;exact Enc).
  assert (B:pc_after (snapped (reset rs)) = next rs).
  { unfold pc_after,next,snapped,reset. simplify_regs. now rewrite BT. }
  split.
  - intros (_&t&H&I). apply (snap_model _ _ _ _ G S) in H.
    destruct H as [-> _]. apply (move_pc _ _ E) in I. now rewrite I,B.
  - intro H. split; [apply snap_safe;exact SP|]. exists (snapped (reset rs)).
    split; [apply (snap_model _ _ _ _ G S);auto|]. apply (move_pc _ _ E).
    rewrite B. exact H.
Qed.

Definition selected rs := after_dir (reset (next rs)).
Lemma loaded_prefix rs last :
  entry_state rs -> (loaded_opening rs last <-> last = selected rs).
Proof.
  intro H. assert (Save:forall s, first rs s <-> s = next rs) by (intro s;apply save;exact H).
  destruct H as (L&(U&O)&PC&Enc&BT&SP).
  assert (J:live (next rs)) by (unfold live,next,pc_next,snapped,reset;simplify_regs;exact L).
  assert (V:user_branch (next rs))
    by (unfold user_branch,next,pc_next,snapped,reset;simplify_regs;exact U).
  assert (P:register_lookup _PC (next rs) = Ox"0000000000102AD4")
    by (unfold next,pc_next,snapped,reset;simplify_regs;rewrite PC;reflexivity).
  assert (F:register_lookup __ThisInstrEnc (next rs) = __A64)
    by (unfold next,pc_next,snapped,reset;simplify_regs;exact Enc).
  assert (G:register_lookup __BranchTaken (next rs) = false)
    by (unfold next,pc_next,snapped,reset;simplify_regs;exact BT).
  unfold selected. rewrite <- (guarded_pair _ _ J V P F G).
  split.
  - intros (s&t&u&v&_&A&_&B&C&_&D&E).
    apply Save in A. subst s. exists t,u,v. auto.
  - intros (t&u&v&B&C&D&E).
    exists (next rs),t,u,v. destruct bytes as (M&Plus&Branch).
    split; [unfold fetched;rewrite PC;exact M|].
    split; [apply Save;reflexivity|]. split; [unfold fetched;rewrite P;exact Plus|].
    split; [exact B|]. split; [exact C|]. split; [|auto].
    destruct B as [_ T]. apply (proj2 (running_add _ J)) in T. destruct T as [-> _].
    apply move_pc in C.
    + unfold fetched. rewrite C. unfold pc_after,final_regs,reset.
      simplify_regs. rewrite G. cbn [negb]. unfold pc_next. simplify_regs.
      rewrite P. exact Branch.
    + unfold final_regs,reset. simplify_regs. exact F.
Qed.

Definition no_overflow rs := AddFlag.overflow_bit
  (sint (register_lookup R1 rs)) (sint (register_lookup R0 rs)) = false.

Lemma in_range rs :
  entry_state rs -> no_overflow rs ->
  ordinary (selected rs) /\ register_lookup _PC (selected rs) = Ox"0000000000102AE8" /\
  register_lookup __ThisInstrEnc (selected rs) = __A64 /\
  register_lookup SP_EL0 (selected rs) = register_lookup SP_EL0 rs /\
  sint (register_lookup R0 (selected rs)) =
    AddFlag.low_signed (sint (register_lookup R1 rs) + sint (register_lookup R0 rs)).
Proof.
  intros (_&(U&G&LR)&PC&Enc&BT&SP) N.
  assert (F:ov (reset (next rs)) = false).
  { unfold ov,next,pc_next,snapped,reset. simplify_regs. exact N. }
  unfold selected,after_dir. rewrite F.
  pose (pre := reset (next rs)).
  assert (V:user_branch pre) by (unfold user_branch,pre,next,pc_next,snapped,reset;simplify_regs;exact U).
  fold pre. unfold taken,before_dir,pc_next,final_regs.
  split.
  - unfold ordinary,user_branch. simplify_regs.
    split.
    + unfold user_branch in V. destruct (register_lookup PSTATE pre). exact V.
    + unfold pre,next,pc_next,snapped,reset. simplify_regs. auto.
  - simplify_regs. unfold pre,next,pc_next,snapped,reset. simplify_regs.
    split; [reflexivity|]. split; [exact Enc|]. split; [reflexivity|apply signed_sum].
Qed.

Definition normal_path rs last :=
  exists mid, loaded_opening rs mid /\ suffix mid last.

Theorem normal_return rs :
  entry_state rs -> no_overflow rs ->
  (exists last, normal_path rs last) /\
  forall last, normal_path rs last ->
    register_lookup _PC last = Ox"0000000000102A48" /\
    register_lookup R1 last = Ox"0000000000000000" /\
    register_lookup R30 last = register_lookup R30 rs /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    sint (register_lookup R0 last) =
      AddFlag.low_signed (sint (register_lookup R1 rs) + sint (register_lookup R0 rs)).
Proof.
  intros H N. destruct (in_range _ H N) as (O&P&E&SP&Sum).
  destruct (suffix_result _ O P E) as ([last R]&All).
  split.
  - exists last,(selected rs). split; [apply (loaded_prefix _ _ H);reflexivity|exact R].
  - intros z (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
    destruct (All z B) as (PC&X&Y&Link&Stack).
    rewrite X,Link,Stack,SP. destruct H as (_&(_&_&LR)&_).
    destruct O as (_&_&Return). rewrite LR,Return. auto.
Qed.

Theorem in_range_call x y sp :
  AddFlag.overflow_bit (sint x) (sint y) = false ->
  (exists last, normal_path (invoke x y sp) last) /\
  forall last, normal_path (invoke x y sp) last ->
    register_lookup _PC last = Ox"0000000000102A48" /\
    register_lookup R1 last = Ox"0000000000000000" /\
    register_lookup R30 last = Ox"0000000000102A48" /\
    register_lookup SP_EL0 last = sp /\
    sint (register_lookup R0 last) = sint x + sint y.
Proof.
  intro F. destruct (entry_possible x y sp) as (H&X&Y&S).
  assert (N:no_overflow (invoke x y sp)) by (unfold no_overflow; now rewrite X,Y).
  destruct (normal_return _ H N) as (SomeRun&All).
  split; [exact SomeRun|]. intros z R. specialize (All z R).
  destruct H as (_&(_&_&LR)&_). rewrite X,Y,S,LR in All.
  destruct (AddFlag.flag_correct (sint x) (sint y) (SailArithmetic.signed_range _) (SailArithmetic.signed_range _))
    as [Bad Sum].
  rewrite Sum in All;auto.
Qed.
Print Assumptions entry_possible.
Print Assumptions loaded_prefix.
Print Assumptions normal_return.
Print Assumptions in_range_call.
