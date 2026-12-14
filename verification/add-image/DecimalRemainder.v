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
Require Import DecimalWords.

Definition low_word (u:Z) : mword 64 :=
  autocast (T := mword) (integer_subrange u 63 0).
Definition subtracted rs :=
  register_set R1 (low_word (uint (register_lookup R2 rs) -
    uint (register_lookup R3 rs) * uint (register_lookup R4 rs)))
    (register_set SEE 691 (reset rs)).

Lemma remainder_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 28))
    (cons (Name SEE) (cons (Name R1) nil)).
Proof. rewrite remainder_word. unfold reset. permit. Qed.

Lemma remainder_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 28)) s tt <-> s = subtracted rs.
Proof.
  split.
  - rewrite remainder_word. unfold reset. intro H. sx_bwd H.
    destruct H as [-> _]. simplify_regs.
    rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
  - destruct (permitted_progress _ _ _ _ (remainder_safe pc rs)) as (t&[]&Exec).
    intro E. subst s. enough (t = subtracted rs) by congruence.
    rewrite remainder_word in Exec. unfold reset in Exec. sx_bwd Exec.
    destruct Exec as [-> _]. simplify_regs.
    rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
Qed.
Print Assumptions remainder_step.
