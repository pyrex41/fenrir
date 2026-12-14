Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Application.
Require Import WrapperSelect SailSite SailCheckMark.
Require Import QuietMove SetterCall.
Definition quiet_zero rs := pc_next (set_QuietMove (clear_branch rs)).
Definition quiet_called rs := setter_call_state (clear_branch (quiet_zero rs)).
Definition setter_path rs last :=
  exists mid, fragment (ranged (page_writes (Name R0))) (Ox"52800000") rs mid /\
    fragment (strict call_writes) setter_call_word mid last.

Ltac expand_quiet :=
  unfold quiet_called,quiet_zero,pc_next,setter_call_state,set_QuietMove,reset,clear_branch;
  simplify_regs.

Lemma setter_path_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setter_path rs last <-> last = quiet_called rs).
Proof.
  intros D P E.
  assert (A:forall s, fragment (ranged (page_writes (Name R0))) (Ox"52800000") rs s
           <-> s = quiet_zero rs).
  { intro s. rewrite (fragment_step _ _ _ _ (set_QuietMove (clear_branch rs))).
    - unfold pc_after. expand_quiet. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply safe_QuietMove.
    - intros pc u. apply step_QuietMove.
    - expand_quiet. exact E. }
  assert (B:forall u,fragment (strict call_writes) setter_call_word (quiet_zero rs) u
           <-> u = quiet_called rs).
  { intro u. rewrite (fragment_step _ _ _ _ (setter_call_state (clear_branch (quiet_zero rs)))).
    - unfold pc_after. expand_quiet. reflexivity.
    - unfold fetched. expand_quiet. rewrite P. vm_compute. reflexivity.
    - intro pc. apply setter_call_safe; [unfold direct,user_branch;expand_quiet;exact D|expand_quiet;rewrite P;reflexivity].
    - intros pc t. apply setter_call_step; [unfold direct,user_branch;expand_quiet;exact D|expand_quiet;rewrite P;reflexivity].
    - expand_quiet. exact E. }
  split.
  - intros (mid&H&K). apply A in H. subst mid. now apply B.
  - intro H. exists (quiet_zero rs). split;[apply A;reflexivity|now apply B].
Qed.
Print Assumptions setter_path_iff.

Theorem setter_reached rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last, setter_path rs last) /\
  forall last, setter_path rs last ->
    register_lookup R0 last = Ox"0000000000000000" /\
    register_lookup _PC last = Ox"0000000000101D80" /\
    register_lookup R30 last = Ox"0000000000101EB0".
Proof.
  intros D P E. split.
  - eexists. apply setter_path_iff;try assumption;reflexivity.
  - intros last H. apply (setter_path_iff _ _ D P E) in H. subst last.
    expand_quiet. repeat split.
Qed.
Print Assumptions setter_reached.
