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

Lemma setter_page pc :
  __DecodeA64 pc (Ox"D0000021" : mword 32) = SEE_guard 35 (page 1 (Ox"0000000000006000")).
Proof.
  chain.
Qed.
Definition setter_reg rs :=
  register_set R1 (Ox"0000000000107000") (register_set SEE 35 (reset rs)).
Lemma setter_reg_step pc rs s : register_lookup _PC rs = Ox"0000000000101D80" ->
  (sexec (reset rs) (__DecodeA64 pc (Ox"D0000021" : mword 32)) s tt <-> s = setter_reg rs).
Proof.
  intro PC. rewrite setter_page. unfold page,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma setter_reg_safe pc rs : register_lookup _PC rs = Ox"0000000000101D80" ->
  exact_writes (reset rs) (__DecodeA64 pc (Ox"D0000021" : mword 32)) (page_writes (Name R1)).
Proof.
  intro PC. rewrite setter_page. unfold page,reset,page_writes. repeat check_write.
Qed.
Definition setter_page_state rs := pc_next (setter_reg (clear_branch rs)).
Lemma setter_page_iff rs s :
  register_lookup _PC rs = Ox"0000000000101D80" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (strict (page_writes (Name R1))) (Ox"D0000021" : mword 32) rs s <->
    s = setter_page_state rs).
Proof.
  intros P E. rewrite (fragment_step _ _ _ _ (setter_reg (clear_branch rs))).
  - unfold pc_after,setter_page_state,setter_reg,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply setter_reg_safe. unfold clear_branch. simplify_regs. exact P.
  - intros pc u. apply setter_reg_step. unfold clear_branch. simplify_regs. exact P.
  - unfold setter_reg,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setter_page.
Print Assumptions setter_reg_step.
Print Assumptions setter_reg_safe.
Print Assumptions setter_page_iff.
