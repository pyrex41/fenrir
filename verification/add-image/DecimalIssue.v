Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds.
Require Import SailReadOnly SailPrefix SailStage SailDescriptor SailLabels
  SailIssue SailTarget SailAlignmentCheck DecimalStore.
Import Defs.
Open Scope Z.

Definition previous_byte rs :=
  add_vec (register_lookup R5 rs) (Ox"FFFFFFFFFFFFFFFF").
Definition low_byte rs : mword 8 :=
  autocast (T := mword) (subrange_vec_dec (register_lookup R1 rs) (8-1) 0).
Definition pending_byte rs d : M unit :=
  Mem_set (previous_byte rs) 1 d (autocast (T := mword) (low_byte rs)) >>
  X_set 5 64 (previous_byte rs) >>
  read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Definition store_request initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\ m = pending_byte rs d.

Lemma issue_byte rs :
  user_branch rs -> labels rs ->
  stage (store_request rs) rs store_byte_pre nil.
Proof.
  intros U L. unfold store_byte_pre,
    decode_strb_imm_aarch64_instrs_memory_single_general_immediate_signed_pre_idx.
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  change (stage (store_request rs) rs
    (undefined_Constraint tt >>= fun _ =>
     execute_aarch64_instrs_memory_single_general_immediate_signed_post_idx
       8 MemOp_STORE 5 false (Ox"FFFFFFFFFFFFFFFF") false 32 false false 1 true false true) nil).
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
  unfold execute_aarch64_instrs_memory_single_general_immediate_signed_post_idx.
  eapply stage_bind; [apply any_bits|]. intros ? _.
  eapply stage_bind; [apply any_bits|]. intros ? _.
  apply Inspect.
  assert (EL : ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E).
  rewrite EL. eapply stage_bind; [exact (plain_access rs MemOp_STORE U L)|]. intros d D.
  assert (Base : reads rs (fun v => v = register_lookup R5 rs) (X_read 5 64)).
  { apply Lookup. apply Returns. apply subrange_full_64. }
  eapply stage_bind; [apply Base|]. intros base ->.
  apply Inspect. apply Stop. split; [reflexivity|].
  exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions issue_byte.
