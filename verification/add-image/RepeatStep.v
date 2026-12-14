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

Require Import RepeatWords.
Definition loop_result (target:mword 64) (again:bool) rs :=
  let r := register_set SEE 69 (reset rs) in
  if again then
    register_set __BranchTaken true
    (register_set _PC target
    (register_set Branchtypetaken BranchType_DIR r))
  else r.
Definition loop_writes (again:bool) :=
  if again then report_writes else [Name SEE]%list.
Definition loop_flag (again:bool) : mword 1 :=
  if again then ('b"0") else ('b"1").

Lemma repeat_digit_safe pc rs again :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A30" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 14)) (loop_writes again).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite repeat_digit. unfold reset,loop_writes,report_writes.
  destruct again; unfold loop_flag in Flag; permit.
Qed.
Print Assumptions repeat_digit_safe.

Lemma repeat_digit_step pc rs s again :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A30" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 14)) s tt <->
   s = loop_result (Ox"0000000000102A14") again rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite repeat_digit. unfold reset.
  destruct again; unfold loop_flag in Flag; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions repeat_digit_step.

Lemma repeat_operand_safe pc rs again :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A38" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 16)) (loop_writes again).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite repeat_operand. unfold reset,loop_writes,report_writes.
  destruct again; unfold loop_flag in Flag; permit.
Qed.
Print Assumptions repeat_operand_safe.

Lemma repeat_operand_step pc rs s again :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A38" ->
  ProcState_Z (register_lookup PSTATE rs) = loop_flag again ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 16)) s tt <->
   s = loop_result (Ox"0000000000102A08") again rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite repeat_operand. unfold reset.
  destruct again; unfold loop_flag in Flag; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions repeat_operand_step.
