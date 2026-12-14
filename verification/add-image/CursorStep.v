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
Require Import DigitWindow.
From Coq Require Import Lia.
Lemma cursor_word pc :
  __DecodeA64 pc (wrapper_word 12) = SEE_guard 18 (addi 2 (Ox"0000000000000001") 2).
Proof. replace (wrapper_word 12) with (Ox"91000442" : mword 32) by reflexivity. chain. Qed.
Print Assumptions cursor_word.
Definition advanced_cursor rs :=
  register_set R2 (adds_sum (register_lookup R2 rs) (Ox"0000000000000001"))
    (register_set SEE 18 (reset rs)).

Lemma cursor_exec pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 12)) s tt <-> s = advanced_cursor rs.
Proof.
  rewrite cursor_word. unfold addi,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. unfold advanced_cursor,reset.
    simplify_regs. rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|].
    unfold advanced_cursor,reset. simplify_regs. rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
Qed.

Lemma cursor_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 12)) (page_writes (Name R2)).
Proof. rewrite cursor_word. unfold addi,reset,page_writes. permit. Qed.

Definition cursor_step rs last :=
  fragment (ranged (page_writes (Name R2))) (wrapper_word 12) rs last.

Lemma cursor_step_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A28" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (cursor_step rs last <-> last = pc_next (advanced_cursor (clear_branch rs))).
Proof.
  intros P E. unfold cursor_step.
  rewrite (fragment_step _ _ _ _ (advanced_cursor (clear_branch rs))).
  - unfold pc_after,advanced_cursor,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply cursor_safe.
  - intros pc t. apply cursor_exec.
  - unfold advanced_cursor,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma cursor_successor rs i :
  register_lookup R2 rs = request_at i -> (i < 128)%nat ->
  register_lookup R2 (pc_next (advanced_cursor (clear_branch rs))) = request_at (S i).
Proof.
  intros Cursor L. unfold pc_next,advanced_cursor,clear_branch. simplify_regs.
  rewrite Cursor. apply bv_eq. rewrite <- !word_unsigned, chez_0014_sum.
  unfold request_at.
  rewrite (proj1 (window_facts _ _ (request_window i ltac:(lia)))),
    (proj1 (window_facts _ _ (request_window (S i) ltac:(lia)))).
  change (uint (Ox"0000000000000001")) with 1.
  rewrite Z.mod_small;lia.
Qed.
Print Assumptions cursor_exec.
Print Assumptions cursor_safe.
Print Assumptions cursor_step_iff.
Print Assumptions cursor_successor.
