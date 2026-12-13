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

(* descriptor_ok omits the security state. The EL2-off path inside
   FullTranslate must also rule out Realm. Check the actual producer. *)
Definition issued op d := descriptor_ok op d /\ AccessDescriptor_ss d <> SS_Realm.

Lemma generated_state rs : user_branch rs -> labels rs ->
  reads rs (fun ss => ss <> SS_Realm) (SecurityStateAtEL EL0).
Proof.
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2).
  read_tree. discriminate.
Qed.

Lemma generated_access rs op : user_branch rs -> labels rs ->
  reads rs (issued op) (CreateAccDescGPR op false false true).
Proof.
  intros U L.
  pose proof (generated_state _ U L) as Sec. pose proof (memory_label _ U L) as MP.
  destruct U as (_&_&_&_&_&_&EL&_). destruct L as (_&F&_).
  assert (A:reads rs (fun d => AccessDescriptor_acctype d = AccessType_GPR /\
                               AccessDescriptor_ss d <> SS_Realm) (NewAccDesc AccessType_GPR)).
  { unfold NewAccDesc. eapply reads_bind; [apply any_descriptor|]. intros d _.
    apply Lookup. apply Lookup. rewrite EL.
    eapply reads_bind; [exact Sec|]. intros ss V.
    eapply reads_bind; [exact MP|]. intros mp _. apply Returns. destruct d; now split. }
  unfold CreateAccDescGPR. eapply reads_bind; [exact A|]. intros d (T&V).
  apply Lookup. rewrite F. apply Returns. destruct d. unfold issued,descriptor_ok.
  repeat split;assumption.
Qed.

Lemma missing_field rs op : user_branch rs -> labels rs ->
  exists d, descriptor_ok op d /\ AccessDescriptor_ss d = SS_Realm.
Proof.
  intros U L. destruct (reads_progress _ _ _ _ (descriptor rs op U L)) as (d&_&D).
  exists {[ d with AccessDescriptor_ss := SS_Realm ]}. destruct d. split;[exact D|reflexivity].
Qed.
Print Assumptions generated_state.
Print Assumptions generated_access.
Print Assumptions missing_field.
