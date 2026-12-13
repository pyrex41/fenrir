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

Require Import SailLegal SailReadOnly SailDescriptor SailWitness.
Require Import SailLabels SailPrefix.
(* The constructed call inherits init_regstate. Unlike sail_model_init,
   the raw record has no usable physical address size. *)
Definition width rs := register_lookup __supported_pa_size rs.
Lemma core_width : width core = 1.
Proof. vm_compute. reflexivity. Qed.

Lemma width_one rs t n : width rs = 1 -> ~sexec rs (AArch64_PAMax tt) t n.
Proof.
  unfold width. intros W H. sx_bwd H.
Qed.

Lemma width_56 rs : width rs = 56 -> reads rs (fun n => n = 56) (AArch64_PAMax tt).
Proof. unfold width. intro W. read_tree. reflexivity. Qed.
Print Assumptions core_width.
Print Assumptions width_one.
Print Assumptions width_56.
