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

(* These are properties of the constructed model state only. *)
Definition labels rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_RME) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_TME) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_MPAMv0p1) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_MPAMv1p1) = false /\
  register_lookup SCR_EL3 rs = Ox"0000000000000000" /\
  register_lookup _MPAM3_EL3 rs = Ox"0000000000000000" /\
  register_lookup MPAM2_EL2 rs = Ox"0000000000000000".

Lemma core_labels : labels core.
Proof. unfold labels. repeat split; try apply bv_eq; vm_compute;reflexivity. Qed.

Lemma state_label rs : user_branch rs -> labels rs ->
  reads rs (fun _ => True) (SecurityStateAtEL EL0).
Proof.
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2).
  read_tree. exact I.
Qed.

Lemma memory_label rs : user_branch rs -> labels rs ->
  reads rs (fun _ => True) (GenMPAMcurEL AccessType_GPR).
Proof.
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2).
  read_tree.
  sx_cbn. sx_rw. sx_cbn.
  match goal with
  | H:choose_prop (ChooseRange _ _) ?i |- context [List.nth_error ?xs (Z.to_nat ?i)] =>
      destruct (valid_pick _ xs i H) as [chosen Index]; rewrite Index
  end.
  read_tree. exact I.
Qed.

Theorem descriptor rs op : user_branch rs -> labels rs ->
  reads rs (descriptor_ok op) (CreateAccDescGPR op false false true).
Proof.
  intros U L. apply gpr_descriptor.
  - destruct U as (_&_&_&_&_&_&EL&_). exact EL.
  - exact (proj1 (proj2 L)).
  - now apply state_label.
  - now apply memory_label.
Qed.
Print Assumptions core_labels.
Print Assumptions state_label.
Print Assumptions memory_label.
Print Assumptions descriptor.
