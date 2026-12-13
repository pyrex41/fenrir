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

(* In this pinned Sail backend the translation notifications are pure
   placeholders. This does not discharge the translation itself. *)
Lemma start_notice tsi : start_translation tsi = returnM tt.
Proof. reflexivity. Qed.

Lemma base_register rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun _ => True) (TTBR0_EL1_read tt).
Proof. fields_tree. exact I. Qed.

Lemma context_el10 rs ss p tg : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun _ => True) (AArch64_TLBContextEL10 ss p tg).
Proof.
  intros U L F. unfold AArch64_TLBContextEL10.
  eapply reads_bind; [apply any_tlb|]. intros ? _.
  eapply reads_bind; [exact (vmid_read _ U L F)|]. intros ? ->.
  pose proof (base_register rs U L F) as ReadBase. destruct F as (Sel&Cnp&Tcr&Sctl). apply Lookup. rewrite Tcr.
  assert (Z:eq_vec (_get_TCR_EL1_Type_A1 (Ox"0000000000000000")) ('b"0") = true) by reflexivity.
  rewrite Z. eapply reads_bind with (P:=fun _ => True).
  - eapply reads_bind; [exact ReadBase|].
    intros t _. apply Returns. exact I.
  - intros ? _. apply Lookup. apply Lookup. rewrite Cnp. apply Returns. exact I.
Qed.

Lemma context_start rs d p : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun tsi =>
       TranslationStartInfo_va tsi = p /\ TranslationStartInfo_size tsi = 8 /\
       TranslationStartInfo_accdesc tsi = d /\ TranslationStartInfo_regime tsi = Regime_EL10)
    (AArch64_GetTranslationStartInfo Regime_EL10 (AccessDescriptor_ss d) d p 8).
Proof.
  intros U L F.
  unfold AArch64_GetTranslationStartInfo,undefined_TGx,AArch64_GetS1TLBContext.
  eapply reads_bind; [apply pick_present|]. intros tg _.
  eapply reads_bind with (P:=fun _ => True).
  - eapply reads_bind; [apply any_tlb|]. intros ? _.
    eapply reads_bind; [apply context_el10;assumption|].
    intros t _. apply Returns. exact I.
  - intros ? _. apply Returns. repeat split.
Qed.
Print Assumptions start_notice.
Print Assumptions base_register.
Print Assumptions context_el10.
Print Assumptions context_start.
