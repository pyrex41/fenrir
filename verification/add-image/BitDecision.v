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

Require Import BitFlags BitBranch.

Lemma comparison_flags rs x :
  uint x = 0 \/ uint x = 1 ->
  valid_flags (compared x rs).
Proof.
  unfold valid_flags,compared. rewrite register_lookup_set.
  destruct (register_lookup PSTATE rs). intros [H|H].
  - assert (D:x = Ox"0000000000000000").
    { apply bv_eq. rewrite <- word_unsigned. exact H. }
    subst x. left. split; apply bv_eq; vm_compute; reflexivity.
  - assert (D:x = Ox"0000000000000001").
    { apply bv_eq. rewrite <- word_unsigned. exact H. }
    subst x. right. split; apply bv_eq; vm_compute; reflexivity.
Qed.
Print Assumptions comparison_flags.

Theorem comparison_result pc rs s :
  (uint (register_lookup R4 rs) = 0 \/ uint (register_lookup R4 rs) = 1) ->
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 9)) s tt ->
  valid_flags s.
Proof.
  intros Bit Run. apply compare_step in Run. subst s. now apply comparison_flags.
Qed.
Print Assumptions comparison_result.
