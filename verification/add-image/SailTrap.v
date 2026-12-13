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
Definition restored rs :=
  register_set SP_EL0 (register_lookup R9 rs) (register_set SEE 18 (reset rs)).
Definition sp0 rs := eq_vec (ProcState_SP (register_lookup PSTATE rs)) ('b"0") = true.
Definition restore_writes := cons (Name SEE) (cons (Name SP_EL0) nil).

Ltac finish_restore rs :=
  rewrite ?subrange_full_64, ?zero_extend_64;
  change (register_set SP_EL0 (adds_sum (register_lookup R9 rs) (Ox"0000000000000000"))
    (register_set SEE 18 (reset rs)) = restored rs);
  rewrite plus_zero; reflexivity.

Lemma restore_step pc rs s :
  sp0 rs ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 3)) s tt <-> s = restored rs).
Proof.
  unfold sp0. intro SP. rewrite restore. unfold addi,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_restore rs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_restore rs].
Qed.
Lemma restore_safe pc rs :
  sp0 rs -> exact_writes (reset rs) (__DecodeA64 pc (at_body 3)) restore_writes.
Proof.
  unfold sp0. intro SP. rewrite restore. unfold addi,reset,restore_writes.
  repeat check_write.
Qed.

Definition at_report rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000102AF0")
  (register_set Branchtypetaken BranchType_DIR
    (register_set SEE 67 (reset rs)))).
Definition report_writes := cons (Name SEE) (cons (Name Branchtypetaken)
  (cons (Name _PC) (cons (Name __BranchTaken) nil))).

Lemma jump_step pc rs s :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AE4" ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 5)) s tt <-> s = at_report rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite to_reporter. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma jump_safe pc rs :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AE4" ->
  exact_writes (reset rs) (__DecodeA64 pc (at_body 5)) report_writes.
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  rewrite to_reporter. unfold reset,report_writes. repeat check_write.
Qed.
Print Assumptions restore_step.
Print Assumptions restore_safe.
Print Assumptions jump_step.
Print Assumptions jump_safe.
