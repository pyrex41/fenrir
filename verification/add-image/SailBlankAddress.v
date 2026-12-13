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


(* The model starts a translation with several partly defined records.
   Account for all allowed choices, even in fields it will overwrite. *)
Ltac next_field lemma :=
  eapply reads_bind with (P:=fun _ => True); [apply lemma|intros ? _].

Lemma any_full_address rs : reads rs (fun _ => True) (undefined_FullAddress tt).
Proof. unfold undefined_FullAddress,undefined_PASpace. repeat discard_field. apply Returns. exact I. Qed.

Lemma any_gpc rs : reads rs (fun _ => True) (undefined_GPCFRecord tt).
Proof. unfold undefined_GPCFRecord,undefined_GPCF. discard_field. next_field any_int. apply Returns. exact I. Qed.

Lemma any_fault rs : reads rs (fun _ => True) (undefined_FaultRecord tt).
Proof.
  unfold undefined_FaultRecord,undefined_Fault,undefined_ErrorState.
  discard_field. next_field any_descriptor. next_field any_full_address. next_field any_gpc.
  next_field any_full_address. repeat discard_field. next_field any_int.
  repeat discard_field. apply Returns. exact I.
Qed.

Lemma any_hints rs : reads rs (fun _ => True) (undefined_MemAttrHints tt).
Proof. unfold undefined_MemAttrHints. repeat discard_field. apply Returns. exact I. Qed.

Lemma any_attributes rs : reads rs (fun _ => True) (undefined_MemoryAttributes tt).
Proof.
  unfold undefined_MemoryAttributes,undefined_MemType,undefined_DeviceType,
    undefined_Shareability,undefined_MemTagType.
  repeat discard_field. next_field any_hints. next_field any_hints.
  repeat discard_field. apply Returns. exact I.
Qed.

Lemma any_address rs : reads rs (fun _ => True) (undefined_AddressDescriptor tt).
Proof.
  unfold undefined_AddressDescriptor.
  next_field any_fault. next_field any_attributes. next_field any_full_address.
  next_field any_tlb. repeat discard_field. apply Returns. exact I.
Qed.

Definition clean_fault d f := FaultRecord_statuscode f = Fault_None /\ FaultRecord_access f = d.

Lemma starts_clean rs d : reads rs (clean_fault d) (NoFault__1 d).
Proof.
  unfold NoFault__1,GPCNoFault. next_field any_fault.
  eapply reads_bind with (P:=fun _ => True).
  - next_field any_gpc. apply Returns. exact I.
  - intros ? _. apply Returns. match goal with f:FaultRecord |- _ => destruct f end. split;reflexivity.
Qed.
Print Assumptions any_full_address.
Print Assumptions any_gpc.
Print Assumptions any_fault.
Print Assumptions any_hints.
Print Assumptions any_attributes.
Print Assumptions any_address.
Print Assumptions starts_clean.
