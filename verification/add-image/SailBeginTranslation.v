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
Require Import SailRegime SailContext SailStage.

Inductive at_full p d : Mon AddressDescriptor -> Prop :=
| Full k : at_full p d (AArch64_FullTranslate p d true >>= k).

Definition route_ready rs :=
  user_branch rs /\ labels rs /\ translation_fields rs /\
  register_lookup SPESampleInFlight rs = false.

Lemma lead_in rs p d :
  route_ready rs -> AccessDescriptor_el d = EL0 ->
  stage (fun t m => t = rs /\ at_full p d m) rs
    (AArch64_TranslateAddress p d true 8) nil.
Proof.
  intros (U&L&F&I) E. unfold AArch64_TranslateAddress.
  apply Inspect. rewrite I,E.
  eapply stage_bind; [exact (regime _ U L)|]. intros r ->.
  eapply stage_bind; [exact (context_start rs d p U L F)|]. intros tsi _.
  rewrite start_notice. apply Stop. split; [reflexivity|apply Full].
Qed.
Print Assumptions lead_in.
