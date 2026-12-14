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

Require Import BitTest.
Definition valid_flags rs :=
  let p := register_lookup PSTATE rs in
  (ProcState_C p = ('b"0") /\ ProcState_Z p = ('b"0")) \/
  (ProcState_C p = ('b"1") /\ ProcState_Z p = ('b"1")).

Lemma fallthrough pc rs s :
  user_branch rs ->
  valid_flags rs ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 10)) s tt <->
   s = register_set SEE 69 (reset rs)).
Proof.
  intros (_&_&_&SPE&_) [[C Z]|[C Z]]; rewrite high_bit; unfold reset; split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions fallthrough.
Lemma fallthrough_safe pc rs :
  user_branch rs -> valid_flags rs ->
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 10)) [Name SEE]%list.
Proof. intros (_&_&_&SPE&_) [[C Z]|[C Z]]; rewrite high_bit; unfold reset; permit. Qed.
Print Assumptions fallthrough_safe.
