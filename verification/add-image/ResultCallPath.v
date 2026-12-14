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
Require Import ResultWords.
Require Import ResultSteps.
Definition result_pointer rs := pc_next (result_reg (clear_branch rs)).
Definition result_sized rs := pc_next (marked (clear_branch (result_pointer rs)) (Ox"0000000000000040")).
Definition result_console_entry rs := result_console_state (clear_branch (result_sized rs)).
Require Import Segment.
Definition result_call_path :=
  [fragment (strict (page_writes (Name R0))) (wrapper_word 29);
   fragment (ranged mark_writes) (wrapper_word 30);
   fragment (strict call_writes) (wrapper_word 31)]%list.

Ltac expand_result :=
  unfold result_console_entry,result_sized,result_pointer,pc_next,result_console_state,result_reg,marked,reset,clear_branch;
  simplify_regs.
Theorem result_call_progress rs :
  sp0 rs -> direct rs -> register_lookup _PC rs = Ox"0000000000102A6C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  progresses regstate result_call_path (fun t => t = result_console_entry rs) rs.
Proof.
  intros S D P E.
  assert (A:forall s,fragment (strict (page_writes (Name R0))) (wrapper_word 29) rs s
           <-> s = result_pointer rs).
  { intro s. rewrite (fragment_step _ _ _ _ (result_reg (clear_branch rs))).
    - unfold pc_after. expand_result. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply result_reg_safe. unfold sp0,clear_branch. simplify_regs. exact S.
    - intros pc u. apply result_reg_step. unfold sp0,clear_branch. simplify_regs. exact S.
    - expand_result. exact E. }
  assert (B:forall t,fragment (ranged mark_writes) (wrapper_word 30) (result_pointer rs) t
           <-> t = result_sized rs).
  { intro t. rewrite (fragment_step _ _ _ _ (marked (clear_branch (result_pointer rs)) (Ox"0000000000000040"))).
    - unfold pc_after. expand_result. reflexivity.
    - unfold fetched. expand_result. rewrite P. vm_compute. reflexivity.
    - intro pc. apply result_length_safe.
    - intros pc u. apply result_length_step.
    - expand_result. exact E. }
  assert (C:forall u,fragment (strict call_writes) (wrapper_word 31) (result_sized rs) u
           <-> u = result_console_entry rs).
  { intro u. rewrite (fragment_step _ _ _ _ (result_console_state (clear_branch (result_sized rs)))).
    - unfold pc_after. expand_result. reflexivity.
    - unfold fetched. expand_result. rewrite P. vm_compute. reflexivity.
    - intro pc. apply result_console_safe; [unfold direct,user_branch;expand_result;exact D|expand_result;rewrite P;reflexivity].
    - intros pc t. apply result_console_step; [unfold direct,user_branch;expand_result;exact D|expand_result;rewrite P;reflexivity].
    - expand_result. exact E. }
  unfold result_call_path.
  eapply segment_step;[exact A|].
  eapply segment_step;[exact B|].
  eapply segment_step;[exact C|reflexivity].
Qed.
Print Assumptions result_call_progress.
