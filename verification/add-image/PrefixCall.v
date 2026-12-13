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
Require Import PrefixWords.
Require Import PrefixSteps.
Definition buffer rs := pc_next (prefix_reg (clear_branch rs)).
Definition sized rs := pc_next (marked (clear_branch (buffer rs)) (Ox"000000000000000F")).
Definition console_entry rs := console_state (clear_branch (sized rs)).
Definition first_console rs last :=
  exists s t, fragment (strict (page_writes (Name R0))) (wrapper_word 35) rs s /\
    fragment (ranged mark_writes) (wrapper_word 36) s t /\
    fragment (strict call_writes) (wrapper_word 37) t last.

Ltac expand_buffer :=
  unfold console_entry,sized,buffer,pc_next,console_state,prefix_reg,marked,reset,clear_branch;
  simplify_regs.
Theorem first_console_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A84" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (first_console rs last <-> last = console_entry rs).
Proof.
  intros D P E.
  assert (A:forall s,fragment (strict (page_writes (Name R0))) (wrapper_word 35) rs s
           <-> s = buffer rs).
  { intro s. rewrite (fragment_step _ _ _ _ (prefix_reg (clear_branch rs))).
    - unfold pc_after. expand_buffer. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply prefix_reg_safe. expand_buffer. exact P.
    - intros pc u. apply prefix_reg_step. expand_buffer. exact P.
    - expand_buffer. exact E. }
  assert (B:forall t,fragment (ranged mark_writes) (wrapper_word 36) (buffer rs) t
           <-> t = sized rs).
  { intro t. rewrite (fragment_step _ _ _ _ (marked (clear_branch (buffer rs)) (Ox"000000000000000F"))).
    - unfold pc_after. expand_buffer. reflexivity.
    - unfold fetched. expand_buffer. rewrite P. vm_compute. reflexivity.
    - intro pc. apply size_safe.
    - intros pc u. apply size_step.
    - expand_buffer. exact E. }
  assert (C:forall u,fragment (strict call_writes) (wrapper_word 37) (sized rs) u
           <-> u = console_entry rs).
  { intro u. rewrite (fragment_step _ _ _ _ (console_state (clear_branch (sized rs)))).
    - unfold pc_after. expand_buffer. reflexivity.
    - unfold fetched. expand_buffer. rewrite P. vm_compute. reflexivity.
    - intro pc. apply console_safe; [unfold direct,user_branch;expand_buffer;exact D|expand_buffer;rewrite P;reflexivity].
    - intros pc t. apply console_step; [unfold direct,user_branch;expand_buffer;exact D|expand_buffer;rewrite P;reflexivity].
    - expand_buffer. exact E. }
  split.
  - intros (s&t&H&J&K). apply A in H. subst s. apply B in J. subst t. now apply C.
  - intro R. exists (buffer rs),(sized rs). split;[apply A;reflexivity|].
    split;[apply B;reflexivity|now apply C].
Qed.
Print Assumptions first_console_iff.
