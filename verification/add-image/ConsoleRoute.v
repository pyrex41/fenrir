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
Require Import ConsoleWords SailSite SailCheckMark.
Require Import ConsoleMoves ConsoleJump.
Definition len_state rs := pc_next (with_length (clear_branch rs)).
Definition buf_state rs := pc_next (with_buffer (clear_branch (len_state rs))).
Definition fd_state rs := pc_next (with_fd (clear_branch (buf_state rs))).
Definition write_state rs := to_write (clear_branch (fd_state rs)).
Definition console_path rs last :=
  exists s t u,
    fragment (ranged (page_writes (Name R2))) (console_word 0) rs s /\
    fragment (ranged (page_writes (Name R1))) (console_word 1) s t /\
    fragment (ranged (page_writes (Name R0))) (console_word 2) t u /\
    fragment (strict write_changes) (console_word 3) u last.

Ltac expand_console :=
  unfold write_state,fd_state,buf_state,len_state,pc_next,to_write,with_fd,
    with_buffer,with_length,reset,clear_branch; simplify_regs.

Lemma console_path_iff rs last :
  user_branch rs -> register_lookup _PC rs = Ox"00000000001022A0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (console_path rs last <-> last = write_state rs).
Proof.
  intros D P E.
  assert (A:forall t, fragment (ranged (page_writes (Name R2))) (console_word 0) rs t
    <-> t = len_state rs).
  { intro t. rewrite (fragment_step _ _ _ _ (with_length (clear_branch rs))).
    - unfold pc_after. expand_console. reflexivity.
    - unfold fetched. expand_console. rewrite P. vm_compute. reflexivity.
    - intro pc. apply length_safe.
    - intros pc s. apply length_step.
    - expand_console. exact E. }
  assert (B:forall t, fragment (ranged (page_writes (Name R1))) (console_word 1) (len_state rs) t
    <-> t = buf_state rs).
  { intro t. rewrite (fragment_step _ _ _ _ (with_buffer (clear_branch (len_state rs)))).
    - unfold pc_after. expand_console. reflexivity.
    - unfold fetched. expand_console. rewrite P. vm_compute. reflexivity.
    - intro pc. apply buffer_safe.
    - intros pc s. apply buffer_step.
    - expand_console. exact E. }
  assert (C:forall t, fragment (ranged (page_writes (Name R0))) (console_word 2) (buf_state rs) t
    <-> t = fd_state rs).
  { intro t. rewrite (fragment_step _ _ _ _ (with_fd (clear_branch (buf_state rs)))).
    - unfold pc_after. expand_console. reflexivity.
    - unfold fetched. expand_console. rewrite P. vm_compute. reflexivity.
    - intro pc. apply fd_safe.
    - intros pc s. apply fd_step.
    - expand_console. exact E. }
  assert (F:fragment (strict write_changes) (console_word 3) (fd_state rs) last
    <-> last = write_state rs).
  { rewrite (fragment_step _ _ _ _ (to_write (clear_branch (fd_state rs)))).
    - unfold pc_after. expand_console. reflexivity.
    - unfold fetched. expand_console. rewrite P. vm_compute. reflexivity.
    - intro pc. apply write_jump_safe;[unfold user_branch;expand_console;exact D|expand_console;rewrite P;reflexivity].
    - intros pc t. apply write_jump_step;[unfold user_branch;expand_console;exact D|expand_console;rewrite P;reflexivity].
    - expand_console. exact E. }
  split.
  - intros (s&t&u&H&J&K&L). apply A in H. subst s. apply B in J. subst t.
    apply C in K. subst u. now apply F.
  - intro R. exists (len_state rs),(buf_state rs),(fd_state rs).
    split;[apply A;reflexivity|]. split;[apply B;reflexivity|].
    split;[apply C;reflexivity|now apply F].
Qed.
Print Assumptions console_path_iff.
