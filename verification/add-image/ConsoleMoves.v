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
Lemma move_zero (x:mword 64) : or_vec (Zeros 64) x = x.
Proof. change (bv_or (Zeros 64) x = x). apply bv_or_0_l. reflexivity. Qed.

Definition with_length rs :=
  register_set R2 (register_lookup R1 rs) (register_set SEE 55 (reset rs)).
Definition with_buffer rs :=
  register_set R1 (register_lookup R0 rs) (register_set SEE 55 (reset rs)).
Definition with_fd rs :=
  register_set R0 (Ox"0000000000000001") (register_set SEE 698 (reset rs)).
Ltac move_equal :=
  rewrite ?subrange_full_64, ?shiftl_0_64, ?move_zero, ?zero_extend_64; reflexivity.

Lemma length_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (console_word 0)) s tt <-> s = with_length rs.
Proof.
  rewrite console_length. unfold move_argument,with_length,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. move_equal.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|move_equal].
Qed.
Lemma length_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (console_word 0)) (page_writes (Name R2)).
Proof. rewrite console_length. unfold move_argument,reset,page_writes. permit. Qed.
Print Assumptions move_zero.
Print Assumptions length_step.
Print Assumptions length_safe.
Lemma buffer_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (console_word 1)) s tt <-> s = with_buffer rs.
Proof.
  rewrite console_buffer. unfold move_argument,with_buffer,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. move_equal.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|move_equal].
Qed.
Lemma buffer_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (console_word 1)) (page_writes (Name R1)).
Proof. rewrite console_buffer. unfold move_argument,reset,page_writes. permit. Qed.
Print Assumptions buffer_step.
Print Assumptions buffer_safe.
Lemma fd_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (console_word 2)) s tt <-> s = with_fd rs.
Proof.
  rewrite console_fd. unfold with_fd,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma fd_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (console_word 2)) (page_writes (Name R0)).
Proof. rewrite console_fd. unfold reset,page_writes. permit. Qed.
Print Assumptions fd_step.
Print Assumptions fd_safe.
