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

Require Import SailReadOnly SailTrap.

Lemma stack_read rs : sp0 rs ->
  reads rs (fun p => p = register_lookup SP_EL0 rs) (SP_read tt).
Proof. unfold sp0. intro S. read_tree. reflexivity. Qed.

Lemma control_read rs : user_branch rs ->
  reads rs (fun c => c = register_lookup SCTLR_EL1 rs) (SCTLR_read__1 tt).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI).
  read_tree. reflexivity.
Qed.

Lemma stack_check rs : user_branch rs -> sp0 rs ->
  IsAligned__1 (register_lookup SP_EL0 rs) 16 = true ->
  reads rs (fun v => v = tt) (CheckSPAlignment tt).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI).
  unfold sp0,IsAligned__1. intros S A.
  assert (N:neq_vec (register_lookup SP_EL0 rs)
    (Align_bits (register_lookup SP_EL0 rs) 16) = false) by (unfold neq_vec;now rewrite A).
  read_tree. rewrite Bool.andb_false_r. read_tree. reflexivity.
Qed.

Lemma byte_order rs : user_branch rs ->
  reads rs (fun b => b = neq_vec (_get_SCTLRType_E0E (register_lookup SCTLR_EL1 rs)) ('b"0"))
    (BigEndian AccessType_GPR).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI).
  destruct (vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_NV2)) eqn:N;
    read_tree; reflexivity.
Qed.
Print Assumptions stack_read.
Print Assumptions control_read.
Print Assumptions stack_check.
Print Assumptions byte_order.
