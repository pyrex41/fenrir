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

Require Import Unbias.
Definition bit_0 rs :=
  register_set R4 (Ox"0000000000000000") (register_set SEE 20 (reset rs)).
Lemma bit_step_0 pc rs s :
  register_lookup R4 rs = Ox"0000000000000030" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 8)) s tt <-> s = bit_0 rs).
Proof.
  intro Count. rewrite unbias_word. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions bit_step_0.
Definition bit_1 rs :=
  register_set R4 (Ox"0000000000000001") (register_set SEE 20 (reset rs)).
Lemma bit_step_1 pc rs s :
  register_lookup R4 rs = Ox"0000000000000031" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 8)) s tt <-> s = bit_1 rs).
Proof.
  intro Count. rewrite unbias_word. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions bit_step_1.
Lemma bit_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 8)) (page_writes (Name R4)).
Proof. rewrite unbias_word. unfold reset,page_writes. permit. Qed.
Print Assumptions bit_safe.
