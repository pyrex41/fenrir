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
Require Import SailRegime SailStage.

Require Import SailContext SailBeginTranslation SailIssued SailBlankAddress.
Require Import SailStageOne SailWidth.

Require Import SailParameters SailRange.

Lemma granule_zero rs :
  reads rs (fun g => g = TGx_4KB)
    (AArch64_S1DecodeTG0 (_get_TCR_EL1_Type_TG0 (Ox"0000000000000000"))).
Proof.
  unfold AArch64_S1DecodeTG0,undefined_TGx.
  discard_field. apply Returns. reflexivity.
Qed.

Definition no_d128 rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_D128) = false.
Lemma core_d128 : no_d128 core.
Proof. vm_compute. reflexivity. Qed.

Lemma short_descriptor rs : no_d128 rs ->
  reads rs (fun b => b = false)
    (and_boolM (Have128BitDescriptorExt tt) (IsTCR2EL1Enabled tt)).
Proof. unfold no_d128. intro H. read_tree. reflexivity. Qed.
Print Assumptions granule_zero.
Print Assumptions core_d128.
Print Assumptions short_descriptor.

Lemma lower_walk rs : no_d128 rs -> translation_fields rs ->
  register_lookup FeatureImpl rs = register_lookup FeatureImpl core ->
  user_branch rs -> labels rs ->
  reads rs (fun w => S1TTWParams_tgx w = TGx_4KB)
    (AArch64_S1TTWParamsEL10 VARange_LOWER).
Proof.
  intros D T F U L. pose proof (base_register _ U L T) as Base.
  pose proof (no_second_stage _ U L T) as EL.
  destruct T as (_&_&Tcr&Sctl).
  unfold AArch64_S1TTWParamsEL10.
  eapply reads_bind; [apply any_params|]. intros w _.
  eapply reads_bind; [exact (short_descriptor _ D)|]. intros b ->.
  destruct w. eapply reads_bind with (P:=eq _); [apply Returns;reflexivity|]. intros v <-.
  eapply reads_bind with (P:=fun w => armv9_types.S1TTWParams_tgx w = TGx_4KB /\
      armv9_types.S1TTWParams_d128 w = ('b"0" : mword 1)).
  - apply Lookup. rewrite Tcr.
    eapply reads_bind; [apply granule_zero|]. intros g ->.
    read_tree. split; reflexivity.
  - intros q [G H]. destruct q. cbn in G,H. subst.
    destruct L as (_&_&_&_&Scr&_). destruct U as (Uf&Uv&Ub&Us&Up&Un&Uel&Ut).
    read_tree. reflexivity.
Qed.
Print Assumptions lower_walk.
