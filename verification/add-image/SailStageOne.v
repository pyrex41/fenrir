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

Lemma any_permissions rs : reads rs (fun _ => True) (undefined_Permissions tt).
Proof. unfold undefined_Permissions. repeat discard_field. apply Returns. exact I. Qed.

Lemma any_walk rs : reads rs (fun _ => True) (undefined_TTWState tt).
Proof.
  unfold undefined_TTWState,undefined_SDFType. discard_field.
  next_field any_int. next_field any_full_address. repeat discard_field.
  next_field any_attributes. next_field any_permissions. apply Returns. exact I.
Qed.

Lemma any_line rs : reads rs (fun _ => True) (undefined_TLBLine tt).
Proof.
  unfold undefined_TLBLine. eapply reads_bind with (P:=fun _ => True).
  - unfold undefined_TLBRecord. next_field any_tlb. next_field any_walk.
    next_field any_int. next_field any_int. repeat discard_field. apply Returns. exact I.
  - intros ? _. discard_field. apply Returns. exact I.
Qed.

(* Move a read-only prefix through the model's early-return wrapper.
   No rewriting of exception paths or the remaining computation. *)
Lemma stage_lift A B rs P Q (m:Mon A) (k:A -> MR B B) ws :
  reads rs P m -> (forall a,P a -> stage Q rs (catch_early_return (k a)) ws) ->
  stage Q rs (catch_early_return (liftR m >>= k)) ws.
Proof.
  intros H K. induction H.
  - now apply K.
  - now apply Inspect.
  - now apply Resolve.
Qed.

Definition reset_fault f :=
  {[ {[ f with FaultRecord_secondstage := false ]} with FaultRecord_s2fs1walk := false ]}.

Definition disabled f p d : Mon (FaultRecord * AddressDescriptor) :=
  catch_early_return (liftR (AArch64_S1DisabledOutput (reset_fault f) Regime_EL10 p d true)).

Lemma disabled_path rs p d f :
  route_ready rs -> AccessDescriptor_acctype d = AccessType_GPR ->
  stage (fun t m => t = rs /\ m = disabled f p d) rs
    (AArch64_S1Translate f Regime_EL10 p true d) nil.
Proof.
  intros (U&L&F&I) G. unfold AArch64_S1Translate.
  eapply stage_lift;[apply any_descriptor|]. intros ? _.
  eapply stage_lift;[apply undef_flag|]. intros ? _.
  eapply stage_lift;[apply undef_flag|]. intros ? _.
  eapply stage_lift;[apply any_line|]. intros ? _.
  rewrite G. eapply stage_lift;[exact (first_disabled _ U L F)|]. intros b ->.
  apply Stop. now split.
Qed.
Print Assumptions any_permissions.
Print Assumptions any_walk.
Print Assumptions any_line.
Print Assumptions stage_lift.
Print Assumptions disabled_path.
