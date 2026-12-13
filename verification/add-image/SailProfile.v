(* Diagnostic for the compiler proof. The generated register record uses
   type defaults. Check the memory-related defaults independently. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailWitness SailOpening SailInvoke.
Import Defs.
Open Scope Z.

Definition fixed_fields rs :=
  neq_vec (_get_SCTLRType_E0E (register_lookup SCTLR_EL1 rs)) ('b"0") = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false.

Lemma core_constants : fixed_fields core.
Proof. vm_compute. split;reflexivity. Qed.
Lemma initial_sample : register_lookup SPESampleInFlight core = true.
Proof. vm_compute. reflexivity. Qed.

Definition profile_tail :=
  read_reg SPESampleInFlight >>= fun active =>
  if active then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Lemma sample_writes rs : register_lookup SPESampleInFlight rs = true ->
  exact_writes rs profile_tail
    (cons (Name SPESampleClass) (cons (Name SPESampleSubclass)
      (cons (Name SPESampleSubclassValid) nil))).
Proof. intro E. unfold profile_tail. repeat check_write. Qed.
Lemma idle_writes rs : register_lookup SPESampleInFlight rs = false ->
  exact_writes rs profile_tail nil.
Proof. intro E. unfold profile_tail. repeat check_write. Qed.
Print Assumptions core_constants.
Print Assumptions initial_sample.
Print Assumptions sample_writes.
Print Assumptions idle_writes.
