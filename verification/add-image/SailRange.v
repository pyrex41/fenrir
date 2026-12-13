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

Lemma lower_range (p:mword 64) : 0 <= uint p < 2^55 ->
  AArch64_GetVARange p = VARange_LOWER.
Proof.
  intro H. assert (B:Z.testbit (uint p) 55 = false).
  { apply Z.testbit_false; [lia|]. rewrite Z.div_small by lia. reflexivity. }
  assert (A:access_vec_dec p 55 = B0).
  { change (bitU_of_bool (Z.testbit (bv_unsigned p) 55) = B0).
    rewrite <- word_unsigned,B. reflexivity. }
  unfold AArch64_GetVARange. rewrite A. reflexivity.
Qed.
Print Assumptions lower_range.

Require Import Link Image Application FrameBytes SailProgram SailSpill SailFinish SailParameters.

(* Bound the entire spill, including its last byte. *)
Lemma spill_ranges l x y : valid l x y -> 0 <= spill l -> spill l + 16 <= 2^55 ->
  let p := down (frame l) in
  AArch64_GetVARange (low_at p) = VARange_LOWER /\
  AArch64_GetVARange (high_at p) = VARange_LOWER.
Proof.
  intros L N B p. destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
  unfold p,low_at,high_at. split; apply lower_range; rewrite word_unsigned.
  - rewrite Lo. lia.
  - rewrite Hi. lia.
Qed.
Print Assumptions spill_ranges.

Lemma lower_request rs ss p :
  AArch64_GetVARange p = VARange_LOWER ->
  reaches rs (AArch64_S1TTWParamsEL10 VARange_LOWER)
    (AArch64_GetS1TTWParams Regime_EL10 ss p).
Proof. intro E. pose proof (get_params rs ss p) as R. now rewrite E in R. Qed.

Example range_boundary :
  AArch64_GetVARange (Ox"007FFFFFFFFFFFFF") = VARange_LOWER /\
  AArch64_GetVARange (Ox"0080000000000000") = VARange_UPPER.
Proof. split; reflexivity. Qed.
Print Assumptions lower_request.
Print Assumptions range_boundary.
