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

Require Import EndWords.
Lemma end_safe pc rs :
  user_branch rs -> register_lookup R4 rs = Ox"0000000000000000" ->
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 18)) [Name SEE]%list.
Proof.
  intros (_&_&_&SPE&_) Z. rewrite end_test_word. unfold reset. permit.
Qed.
Print Assumptions end_safe.

Lemma end_step pc rs s :
  user_branch rs -> register_lookup R4 rs = Ox"0000000000000000" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 18)) s tt <->
    s = register_set SEE 117 (reset rs)).
Proof.
  intros U Z.
  assert (Run:forall t, sexec (reset rs) (__DecodeA64 pc (wrapper_word 18)) t tt ->
      t = register_set SEE 117 (reset rs)).
  { intros t H. destruct U as (_&_&_&SPE&_). rewrite end_test_word in H.
    unfold reset in *. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split;[apply Run|]. intro E.
  destruct (permitted_progress _ _ _ _ (end_safe pc rs U Z)) as (t&[]&H).
  rewrite E, <- (Run t H). exact H.
Qed.
Print Assumptions end_step.
