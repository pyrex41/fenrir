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
(* Follow FullTranslate up to stage one. On a fault-free return, inspect
   the rest of FullTranslate with the actual model state after stage one.
   The outer TranslateAddress still has its own remaining checks. *)
Inductive at_first p d : Mon AddressDescriptor -> Prop :=
| First f (k:FaultRecord * AddressDescriptor -> Mon AddressDescriptor) :
    clean_fault d f ->
    (forall rs g a, route_ready rs -> FaultRecord_statuscode g = Fault_None ->
      reads rs (fun result => result = a) (k (g,a))) ->
    at_first p d (AArch64_S1Translate f Regime_EL10 p true d >>= k).

Lemma full_path rs p op d :
  route_ready rs -> issued op d ->
  stage (fun t m => t = rs /\ at_first p d m) rs (AArch64_FullTranslate p d true) nil.
Proof.
  intros (U&L&F&I) ((_&E&_)&N). unfold AArch64_FullTranslate.
  eapply stage_bind; [apply undef_flag|]. intros ? _. rewrite E.
  eapply stage_bind; [exact (regime _ U L)|]. intros r ->.
  eapply stage_bind; [apply starts_clean|]. intros f H.
  eapply stage_bind; [apply any_address|]. intros ? _. apply Stop.
  split; [reflexivity|]. apply First. exact H.
  intros t g addr (V&B&C&_) G. cbv zeta. rewrite G.
  pose proof (no_second_stage t V B C) as Off.
  eapply reads_bind; [exact Off|]. intros b ->.
  assert (NotRealm: generic_eq (AccessDescriptor_ss d) SS_Realm = false)
    by (destruct (AccessDescriptor_ss d); first [reflexivity|contradiction]).
  rewrite NotRealm.
  eapply reads_bind; [exact Off|]. intros b ->. apply Returns. reflexivity.
Qed.
Print Assumptions full_path.
