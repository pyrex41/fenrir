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

(* The first instruction after the prefix call locates the page containing
   the reporter's saved source pointer. *)
Lemma location_page pc :
  __DecodeA64 pc (wrapper_word 38) = SEE_guard 35 (page 0 (Ox"0000000000006000")).
Proof.
  replace (wrapper_word 38) with (Ox"D0000020" : mword 32) by reflexivity. chain.
Qed.
Definition location_reg rs :=
  register_set R0 (Ox"0000000000108000") (register_set SEE 35 (reset rs)).
Lemma location_reg_step pc rs s : register_lookup _PC rs = Ox"0000000000102A90" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 38)) s tt <-> s = location_reg rs).
Proof.
  intro PC. rewrite location_page. unfold page,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma location_reg_safe pc rs : register_lookup _PC rs = Ox"0000000000102A90" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 38)) (page_writes (Name R0)).
Proof.
  intro PC. rewrite location_page. unfold page,reset,page_writes. repeat check_write.
Qed.
Definition page_state rs := pc_next (location_reg (clear_branch rs)).
Lemma location_page_iff rs s :
  register_lookup _PC rs = Ox"0000000000102A90" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (strict (page_writes (Name R0))) (wrapper_word 38) rs s <->
    s = page_state rs).
Proof.
  intros P E. rewrite (fragment_step _ _ _ _ (location_reg (clear_branch rs))).
  - unfold pc_after,page_state,location_reg,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply location_reg_safe. unfold clear_branch. simplify_regs. exact P.
  - intros pc u. apply location_reg_step. unfold clear_branch. simplify_regs. exact P.
  - unfold location_reg,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions location_page.
Print Assumptions location_reg_step.
Print Assumptions location_reg_safe.
Print Assumptions location_page_iff.
