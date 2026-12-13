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

Lemma any_params rs : reads rs (fun _ => True) (undefined_S1TTWParams tt).
Proof.
  unfold undefined_S1TTWParams,undefined_MAIRType,undefined_S1PIRType,undefined_TGx.
  repeat discard_field. apply Returns. exact I.
Qed.

Lemma get_params rs ss p :
  reaches rs (AArch64_S1TTWParamsEL10 (AArch64_GetVARange p))
    (AArch64_GetS1TTWParams Regime_EL10 ss p).
Proof.
  unfold AArch64_GetS1TTWParams. eapply reaches_bind;[apply any_params|].
  intros ? _. apply Here.
Qed.

Definition wrapped {A} (m:Mon A) : Mon A := catch_early_return (liftR m).

Lemma wrapped_bind A B rs P Q (m:Mon A) (k:A -> Mon B) ws :
  reads rs P m -> (forall a,P a -> stage Q rs (wrapped (k a)) ws) ->
  stage Q rs (wrapped (m >>= k)) ws.
Proof.
  intros H K. induction H;[now apply K|now apply Inspect|now apply Resolve].
Qed.

Definition clear_guard rs := register_set InGuardedPage false rs.

Inductive at_params p d : Mon (FaultRecord * AddressDescriptor) -> Prop :=
| Params k :
    (forall w rs, exists rest, stage (fun t m => t = clear_guard rs /\ m = rest) rs
      (wrapped (k w)) (cons (Name InGuardedPage) nil)) ->
    at_params p d (wrapped (AArch64_GetS1TTWParams Regime_EL10 (AccessDescriptor_ss d) p >>= k)).

Lemma before_params rs p d f :
  stage (fun t m => t = rs /\ at_params p d m) rs (disabled f p d) nil.
Proof.
  unfold disabled,AArch64_S1DisabledOutput.
  eapply wrapped_bind;[apply any_address|]. intros ? _. apply Stop.
  split; [reflexivity|]. apply Params. intros w t. eexists. apply Update. apply Stop. split;reflexivity.
Qed.

Lemma guarded_write A rs (rest:Mon A) :
  stage (fun t m => t = clear_guard rs /\ m = wrapped rest) rs
    (wrapped (SetInGuardedPage false >> rest)) (cons (Name InGuardedPage) nil).
Proof. apply Update. apply Stop. now split. Qed.

Lemma guarded_width rs : width rs = 56 ->
  reads (clear_guard rs) (fun n => n = 56) (AArch64_PAMax tt).
Proof. intro W. apply width_56. unfold width,clear_guard. simplify_regs. exact W. Qed.

Print Assumptions any_params.
Print Assumptions get_params.
Print Assumptions wrapped_bind.
Print Assumptions before_params.
Print Assumptions guarded_write.
Print Assumptions guarded_width.
