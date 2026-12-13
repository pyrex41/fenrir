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

(* Translation setup for the generated pair.fen call, under the same
   constructed register profile as the instruction proofs. *)
Lemma regime rs : user_branch rs -> labels rs ->
  reads rs (fun r => r = Regime_EL10) (TranslationRegime EL0).
Proof.
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2).
  read_tree. reflexivity.
Qed.
Print Assumptions regime.

Definition translation_fields rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_SEL2) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_TTCNP) = false /\
  register_lookup TCR_EL1 rs = Ox"0000000000000000" /\
  register_lookup SCTLR_EL1 rs = Ox"0000000000000000".

Lemma translation_defaults : translation_fields core.
Proof. unfold translation_fields. repeat split; try apply bv_eq; vm_compute;reflexivity. Qed.

Ltac fields_tree :=
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2) (Sel&Cnp&Tcr&Sctl);
  read_tree.

Lemma no_second_stage rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun b => b = false) (EL2Enabled tt).
Proof. fields_tree. reflexivity. Qed.

Lemma first_disabled rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun b => b = false) (AArch64_S1Enabled Regime_EL10 AccessType_GPR).
Proof. fields_tree. reflexivity. Qed.

Lemma vmid_read rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun v => v = VMID_NONE) (VMID_read tt).
Proof. fields_tree. reflexivity. Qed.

Lemma any_int rs : reads rs (fun _ => True) (undefined_int tt).
Proof. read_tree. exact I. Qed.

Lemma any_tlb rs : reads rs (fun _ => True) (undefined_TLBContext tt).
Proof.
  unfold undefined_TLBContext,undefined_SecurityState,undefined_Regime,undefined_PASpace,
    undefined_TGx.
  repeat discard_field. eapply reads_bind;[apply any_int|]. intros ? _.
  repeat discard_field. apply Returns. exact I.
Qed.
Print Assumptions translation_defaults.
Print Assumptions no_second_stage.
Print Assumptions first_disabled.
Print Assumptions vmid_read.
Print Assumptions any_int.
Print Assumptions any_tlb.
