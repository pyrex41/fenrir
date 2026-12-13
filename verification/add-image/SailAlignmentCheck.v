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

Require Import SailIssued.

Definition plain_gpr op d := issued op d /\
  AccessDescriptor_a32lsmd d = false /\ AccessDescriptor_tagaccess d = false.

Lemma plain_access rs op : user_branch rs -> labels rs ->
  reads rs (plain_gpr op) (CreateAccDescGPR op false false true).
Proof.
  intros U L.
  pose proof (generated_state _ U L) as Sec. pose proof (memory_label _ U L) as MP.
  destruct U as (_&_&_&_&_&_&EL&_). destruct L as (_&F&_).
  assert (A:reads rs (fun d => AccessDescriptor_acctype d = AccessType_GPR /\
                               AccessDescriptor_ss d <> SS_Realm /\
                               AccessDescriptor_a32lsmd d = false /\ AccessDescriptor_tagaccess d = false) (NewAccDesc AccessType_GPR)).
  { unfold NewAccDesc. eapply reads_bind; [apply any_descriptor|]. intros d _.
    apply Lookup. apply Lookup. rewrite EL.
    eapply reads_bind; [exact Sec|]. intros ss V.
    eapply reads_bind; [exact MP|]. intros mp _. apply Returns. destruct d; repeat split; assumption. }
  unfold CreateAccDescGPR. eapply reads_bind; [exact A|]. intros d (T&V&A32&Tag).
  apply Lookup. rewrite F. apply Returns. destruct d. unfold plain_gpr,issued,descriptor_ok.
  repeat split;assumption.
Qed.

Lemma gpr_aligned rs op d n attrs :
  plain_gpr op d ->
  reads rs (fun b => b = false) (AArch64_S1HasAlignmentFault d true n attrs).
Proof.
  intros (((T&_)&_)&A&Tag).
  unfold AArch64_S1HasAlignmentFault. rewrite T,A,Tag.
  apply Lookup. destruct (vec_access_dec (register_lookup FeatureImpl rs)
    (num_of_Feature FEAT_MTE)); apply Returns;
    change (andb (generic_eq (MemoryAttributes_memtype attrs) MemType_Device) false = false);
    apply Bool.andb_false_r.
Qed.
Print Assumptions plain_access.
Print Assumptions gpr_aligned.

(* The old field list also accepts a descriptor that changes the answer. *)
Lemma changed_alignment rs op d attrs :
  plain_gpr op d ->
  MemoryAttributes_memtype attrs = MemType_Device ->
  MemoryAttributes_device attrs = DeviceType_nGnRnE ->
  let changed := {[ d with AccessDescriptor_a32lsmd := true ]} in
  issued op changed /\ ~ plain_gpr op changed /\
  reads rs (fun b => b = true)
    (AArch64_S1HasAlignmentFault changed true ('b"0") attrs).
Proof.
  intros (D&A&Tag) M V changed.
  assert (T:AccessDescriptor_acctype changed = AccessType_GPR).
  { unfold changed. destruct d. exact (proj1 (proj1 D)). }
  assert (G:AccessDescriptor_tagaccess changed = false).
  { unfold changed. destruct d. exact Tag. }
  assert (X:AccessDescriptor_a32lsmd changed = true).
  { unfold changed. destruct d. reflexivity. }
  split; [unfold changed;destruct d;exact D|].
  split;[intros (_&E&_);congruence|].
  unfold AArch64_S1HasAlignmentFault. rewrite T,G,X,M,V.
  apply Lookup. destruct (vec_access_dec (register_lookup FeatureImpl rs)
    (num_of_Feature FEAT_MTE)); apply Returns;reflexivity.
Qed.
Print Assumptions changed_alignment.
