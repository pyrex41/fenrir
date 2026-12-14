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
Require Import ReleaseWords ClearValue.
Require Import ReleaseSteps.
Definition after_release rs := pc_next (released (clear_branch rs)).
Definition after_zero rs := pc_next (set_ClearValue (clear_branch (after_release rs))).
Definition at_exit rs := to_exit (clear_branch (after_zero rs)).
Require Import Segment.
Definition release_path :=
  [fragment (ranged restore_writes) (wrapper_word 32);
   fragment (ranged (page_writes (Name R0))) (wrapper_word 33);
   fragment (strict exit_changes) (wrapper_word 34)]%list.

Ltac expand_release :=
  unfold at_exit,after_zero,after_release,pc_next,to_exit,released,set_ClearValue,reset,clear_branch;
  simplify_regs.
Theorem release_progress rs :
  sp0 rs -> user_branch rs -> register_lookup _PC rs = Ox"0000000000102A78" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  progresses regstate release_path (fun t => t = at_exit rs) rs.
Proof.
  intros S D P E.
  assert (A:forall s,fragment (ranged restore_writes) (wrapper_word 32) rs s
           <-> s = after_release rs).
  { intro s. rewrite (fragment_step _ _ _ _ (released (clear_branch rs))).
    - unfold pc_after. expand_release. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply release_safe. unfold sp0,clear_branch. simplify_regs. exact S.
    - intros pc u. apply release_step. unfold sp0,clear_branch. simplify_regs. exact S.
    - expand_release. exact E. }
  assert (B:forall t,fragment (ranged (page_writes (Name R0))) (wrapper_word 33) (after_release rs) t
           <-> t = after_zero rs).
  { intro t. rewrite (fragment_step _ _ _ _ (set_ClearValue (clear_branch (after_release rs)))).
    - unfold pc_after. expand_release. reflexivity.
    - unfold fetched. expand_release. rewrite P. vm_compute. reflexivity.
    - intro pc. rewrite return_zero_word. apply safe_ClearValue.
    - intros pc u. rewrite return_zero_word. apply step_ClearValue.
    - expand_release. exact E. }
  assert (C:forall u,fragment (strict exit_changes) (wrapper_word 34) (after_zero rs) u
           <-> u = at_exit rs).
  { intro u. rewrite (fragment_step _ _ _ _ (to_exit (clear_branch (after_zero rs)))).
    - unfold pc_after. expand_release. reflexivity.
    - unfold fetched. expand_release. rewrite P. vm_compute. reflexivity.
    - intro pc. apply exit_jump_safe; [unfold user_branch;expand_release;exact D|expand_release;rewrite P;reflexivity].
    - intros pc t. apply exit_jump_step; [unfold user_branch;expand_release;exact D|expand_release;rewrite P;reflexivity].
    - expand_release. exact E. }
  unfold release_path.
  eapply segment_step;[exact A|].
  eapply segment_step;[exact B|].
  eapply segment_step;[exact C|reflexivity].
Qed.
Print Assumptions release_progress.
