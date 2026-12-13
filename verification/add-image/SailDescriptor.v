(* Descriptor construction for Fenrir's EL0 checked-add instructions.
   Use the model's field setters and its own legal choice sets. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailReadOnly SailPrefix.
Import Defs.
Open Scope Z.

Lemma any_bits rs n : reads rs (fun _ => True) (undefined_bitvector n).
Proof. read_tree. exact I. Qed.

Ltac discard_field :=
  eapply reads_bind with (P:=fun _ => True);
    [first [simple apply undef_flag | apply any_bits | apply pick_present] | intros ? _].

Lemma any_mpam rs : reads rs (fun _ => True) (undefined_MPAMinfo tt).
Proof.
  unfold undefined_MPAMinfo,undefined_PARTIDspaceType.
  repeat discard_field. apply Returns. exact I.
Qed.

Lemma any_descriptor rs : reads rs (fun _ => True) (undefined_AccessDescriptor tt).
Proof.
  unfold undefined_AccessDescriptor,undefined_AccessType,undefined_SecurityState,
    undefined_MemAtomicOp,undefined_CacheOp,undefined_CacheOpScope,undefined_CacheType,
    undefined_VARange.
  repeat discard_field. eapply reads_bind; [apply any_mpam|].
  intros ? _. apply Returns. exact I.
Qed.

Definition descriptor_ok op d :=
  AccessDescriptor_acctype d = AccessType_GPR /\
  AccessDescriptor_el d = EL0 /\
  AccessDescriptor_read d = generic_eq op MemOp_LOAD /\
  AccessDescriptor_write d = generic_eq op MemOp_STORE /\
  AccessDescriptor_tagchecked d = true /\
  AccessDescriptor_nontemporal d = false /\
  AccessDescriptor_transactional d = false.

Theorem gpr_descriptor rs op :
  ProcState_EL (register_lookup PSTATE rs) = EL0 ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_TME) = false ->
  reads rs (fun _ => True) (SecurityStateAtEL EL0) ->
  reads rs (fun _ => True) (GenMPAMcurEL AccessType_GPR) ->
  reads rs (descriptor_ok op) (CreateAccDescGPR op false false true).
Proof.
  intros EL F Sec MP.
  assert (A:reads rs (fun d => AccessDescriptor_acctype d = AccessType_GPR)
             (NewAccDesc AccessType_GPR)).
  { unfold NewAccDesc. eapply reads_bind; [apply any_descriptor|]. intros d _.
    apply Lookup. apply Lookup. rewrite EL.
    eapply reads_bind; [exact Sec|]. intros ss _.
    eapply reads_bind; [exact MP|]. intros mp _. apply Returns. destruct d; reflexivity. }
  unfold CreateAccDescGPR. eapply reads_bind; [exact A|]. intros d D.
  apply Lookup. rewrite F. apply Returns.
  unfold descriptor_ok. destruct d. repeat split; exact D.
Qed.
Print Assumptions any_bits.
Print Assumptions any_mpam.
Print Assumptions any_descriptor.
Print Assumptions gpr_descriptor.
