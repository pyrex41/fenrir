(* The architectural fragment stops before the first reporter memory access. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailCall SailTarget SailNext SailRetry SailOpening SailFetch SailReturnPath SailInvoke SailTrap SailRoute.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition over rs := AddFlag.overflow_bit
  (sint (register_lookup R1 rs)) (sint (register_lookup R0 rs)) = true.

Lemma at_restore rs : entry_state rs -> over rs ->
  sp0 (selected rs) /\ user_branch (selected rs) /\
  register_lookup _PC (selected rs) = Ox"0000000000102ADC" /\
  register_lookup __ThisInstrEnc (selected rs) = __A64 /\
  register_lookup R9 (selected rs) = register_lookup SP_EL0 rs /\
  register_lookup R30 (selected rs) = Ox"0000000000102A48".
Proof.
  intros (_&(U&G&LR)&PC&Enc&BT&SP) O.
  assert (F:ov (reset (next rs)) = true).
  { unfold ov,next,pc_next,snapped,reset. simplify_regs. exact O. }
  unfold selected,after_dir. rewrite F.
  pose (pre := reset (next rs)).
  assert (V:user_branch pre) by (unfold user_branch,pre,next,pc_next,snapped,reset;simplify_regs;exact U).
  assert (A:sp0 pre) by (unfold sp0,pre,next,pc_next,snapped,reset;simplify_regs;exact SP).
  fold pre. unfold before_dir,pc_next,final_regs.
  split.
  - unfold sp0 in *. simplify_regs. destruct (register_lookup PSTATE pre). exact A.
  - split.
    + unfold user_branch in *. simplify_regs. destruct (register_lookup PSTATE pre). exact V.
    + simplify_regs. unfold pre,next,pc_next,snapped,reset. simplify_regs.
      rewrite PC. split; [reflexivity|]. auto.
Qed.

Definition overflow_prefix rs last :=
  exists mid, loaded_opening rs mid /\ route mid last.

Theorem report_entry x y sp :
  AddFlag.overflow_bit (sint x) (sint y) = true ->
  (exists last, overflow_prefix (invoke x y sp) last) /\
  forall last, overflow_prefix (invoke x y sp) last ->
    register_lookup _PC last = Ox"0000000000102AF0" /\
    register_lookup SP_EL0 last = sp /\
    register_lookup R1 last = Ox"0000000000000001" /\
    register_lookup R30 last = Ox"0000000000102A48" /\
    fetched last (at_body 8).
Proof.
  intro F. destruct (entry_possible x y sp) as (H&X&Y&S).
  assert (O:over (invoke x y sp)) by (unfold over;now rewrite X,Y).
  destruct (at_restore _ H O) as (SP&U&P&E&R&L).
  destruct (route_result _ SP U P E) as ([last A]&All).
  split.
  - exists last,(selected (invoke x y sp)).
    split; [apply (loaded_prefix _ _ H);reflexivity|exact A].
  - intros z (mid&B&C). apply (loaded_prefix _ _ H) in B. subst mid.
    specialize (All z C). rewrite R,L,S in All. exact All.
Qed.
Print Assumptions at_restore.
Print Assumptions report_entry.
