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

Require Import FormatWords FormatMask.
Definition low_state rs :=
  register_set R3 (and_vec (register_lookup R0 rs) (Ox"0000000000000001"))
    (register_set SEE 40 (reset rs)).
Definition ascii_state rs :=
  register_set R3 (adds_sum (register_lookup R3 rs) (Ox"0000000000000030"))
    (register_set SEE 18 (reset rs)).

Lemma low_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 23)) s tt <-> s = low_state rs.
Proof.
  rewrite low_digit_decode. unfold low_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions low_step.
Lemma low_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 23)) (page_writes (Name R3)).
Proof. rewrite low_digit_decode. unfold reset,page_writes. permit. Qed.
Print Assumptions low_safe.

Lemma ascii_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 24)) s tt <-> s = ascii_state rs.
Proof.
  rewrite ascii_word. unfold addi,ascii_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions ascii_step.
Lemma ascii_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 24)) (page_writes (Name R3)).
Proof. rewrite ascii_word. unfold addi,reset,page_writes. permit. Qed.
Print Assumptions ascii_safe.
