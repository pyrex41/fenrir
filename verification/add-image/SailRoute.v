Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailCall SailTarget SailNext SailRetry SailOpening SailGuarded SailFetch SailLegal SailReturnPath SailCheckMark SailSuccess SailTrap.
Import Defs.
Open Scope Z.

(* One fixed-width instruction in the immutable image view. Keep the
   choice and write policy as an explicit parameter to this composition. *)
Definition strict ws rs (m:Mon unit) := exact_writes rs m ws.
Definition ranged ws rs (m:Mon unit) := permitted rs m ws.
Definition fragment (policy:regstate -> Mon unit -> Prop) instr rs last :=
  let m := __DecodeA64 (uint (register_lookup _PC rs)) instr in
  fetched rs instr /\ exists s t,
    sexec rs (write_reg __BranchTaken false) s tt /\
    policy (reset s) m /\ sexec (reset s) m t tt /\ increment t last.

Lemma fragment_step policy instr rs last output :
  fetched rs instr ->
  (forall pc, policy (reset (clear_branch rs)) (__DecodeA64 pc instr)) ->
  (forall pc s, sexec (reset (clear_branch rs)) (__DecodeA64 pc instr) s tt <-> s = output) ->
  register_lookup __ThisInstrEnc output = __A64 ->
  (fragment policy instr rs last <-> last = pc_after output).
Proof.
  intros Fetch Safe Step E. unfold fragment. split.
  - intros (_&s&t&A&_&B&C). apply clear_step in A. subst s.
    apply Step in B. subst t. now apply (move_pc _ _ E).
  - intro R. split; [exact Fetch|]. exists (clear_branch rs),output.
    split; [apply clear_step;reflexivity|]. split; [apply Safe|].
    split; [apply Step;reflexivity|now apply (move_pc _ _ E)].
Qed.

Definition back rs := pc_next (restored (clear_branch rs)).
Definition fail_code rs := pc_next (marked (clear_branch rs) (Ox"0000000000000001")).
Definition redirect rs := at_report (clear_branch rs).
Definition before_push rs := redirect (fail_code (back rs)).
Definition route rs last :=
  exists s t, fragment (strict restore_writes) (at_body 3) rs s /\
    fragment (ranged mark_writes) (at_body 4) s t /\
    fragment (strict report_writes) (at_body 5) t last.

Lemma restore_fragment rs last :
  sp0 rs -> register_lookup _PC rs = Ox"0000000000102ADC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (strict restore_writes) (at_body 3) rs last <-> last = back rs).
Proof.
  intros SP P E.
  assert (H:sp0 (clear_branch rs)) by (unfold sp0,clear_branch;simplify_regs;exact SP).
  rewrite (fragment_step _ _ _ _ (restored (clear_branch rs))).
  - unfold pc_after,back,restored,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply restore_safe. exact H.
  - intros pc s. apply restore_step. exact H.
  - unfold restored,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma mark_fragment rs last :
  register_lookup _PC rs = Ox"0000000000102AE0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (ranged mark_writes) (at_body 4) rs last <-> last = fail_code rs).
Proof.
  intros P E.
  rewrite (fragment_step _ _ _ _ (marked (clear_branch rs) (Ox"0000000000000001"))).
  - unfold pc_after,fail_code,marked,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. exact (proj2 (mark_safe pc (clear_branch rs))).
  - intros pc s. apply mark_fail.
  - unfold marked,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma jump_fragment rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AE4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (strict report_writes) (at_body 5) rs last <-> last = redirect rs).
Proof.
  intros U P E.
  assert (V:user_branch (clear_branch rs)) by
    (unfold user_branch,clear_branch;simplify_regs;exact U).
  assert (C:register_lookup _PC (clear_branch rs) = Ox"0000000000102AE4")
    by (unfold clear_branch;simplify_regs;exact P).
  rewrite (fragment_step _ _ _ _ (at_report (clear_branch rs))).
  - unfold pc_after,redirect,at_report. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply jump_safe;assumption.
  - intros pc s. apply jump_step;assumption.
  - unfold at_report,reset,clear_branch. simplify_regs. exact E.
Qed.

Theorem route_iff rs last :
  sp0 rs -> user_branch rs ->
  register_lookup _PC rs = Ox"0000000000102ADC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (route rs last <-> last = before_push rs).
Proof.
  intros S U P E.
  assert (M:forall t, fragment (ranged mark_writes) (at_body 4) (back rs) t
                      <-> t = fail_code (back rs)).
  { intro t. apply mark_fragment;unfold back,pc_next,restored,reset,clear_branch;
    simplify_regs; [rewrite P;reflexivity|exact E]. }
  assert (J:fragment (strict report_writes) (at_body 5) (fail_code (back rs)) last
            <-> last = before_push rs).
  { unfold before_push. apply jump_fragment.
    - unfold user_branch,fail_code,back,pc_next,restored,marked,reset,clear_branch.
      simplify_regs. exact U.
    - unfold fail_code,back,pc_next,restored,marked,reset,clear_branch.
      simplify_regs. rewrite P. reflexivity.
    - unfold fail_code,back,pc_next,restored,marked,reset,clear_branch.
      simplify_regs. exact E. }
  split.
  - intros (s&t&A&B&C). apply (restore_fragment _ _ S P E) in A. subst s.
    apply M in B. subst t. now apply J.
  - intro R. exists (back rs),(fail_code (back rs)).
    split; [apply (restore_fragment _ _ S P E);reflexivity|].
    split; [apply M;reflexivity|now apply J].
Qed.

Theorem route_result rs :
  sp0 rs -> user_branch rs ->
  register_lookup _PC rs = Ox"0000000000102ADC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last, route rs last) /\
  forall last, route rs last ->
    register_lookup _PC last = Ox"0000000000102AF0" /\
    register_lookup SP_EL0 last = register_lookup R9 rs /\
    register_lookup R1 last = Ox"0000000000000001" /\
    register_lookup R30 last = register_lookup R30 rs /\
    fetched last (at_body 8).
Proof.
  intros S U P E. split.
  - exists (before_push rs). apply (route_iff _ _ S U P E). reflexivity.
  - intros last H. apply (route_iff _ _ S U P E) in H. subst last.
    unfold fetched,before_push,redirect,at_report,fail_code,back,pc_next,restored,marked,reset,clear_branch.
    simplify_regs. vm_compute. repeat split.
Qed.
Print Assumptions fragment_step.
Print Assumptions route_iff.
Print Assumptions route_result.
