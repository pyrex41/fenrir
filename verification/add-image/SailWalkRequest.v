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
Require Import SailWalkFull SailFinish SailSpill SailProgram Application FrameBytes.

Lemma prefix_reads A rs (m goal:Mon A) P :
  reaches rs goal m -> reads rs P goal -> reads rs P m.
Proof.
  intros H E. induction H; [exact E|now apply Lookup|now apply Select].
Qed.

Theorem spill_parameters rs l x y ss :
  valid l x y -> 0 <= spill l -> spill l + 16 <= 2^55 ->
  translation_fields rs ->
  register_lookup FeatureImpl rs = register_lookup FeatureImpl core ->
  user_branch rs -> labels rs ->
  let p := down (frame l) in
  let granule a := reads rs (fun w => S1TTWParams_tgx w = TGx_4KB)
    (AArch64_GetS1TTWParams Regime_EL10 ss a) in
  granule (low_at p) /\ granule (high_at p).
Proof.
  intros L N B T F U K p granule.
  assert (D:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  destruct (spill_ranges _ _ _ L N B) as (A&C).
  split; unfold granule,p.
  all:
    eapply prefix_reads; [apply lower_request;assumption|exact (lower_walk _ D T F U K)].
Qed.
Print Assumptions prefix_reads.
Print Assumptions spill_parameters.
