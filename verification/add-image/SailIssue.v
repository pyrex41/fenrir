(* Trace the real STR instruction in the compiled pair.fen reporter
   to the exact residual memory operation. No memory reply is supplied. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds.
Require Import SailNext SailCall SailOpening SailTarget SailTransfer SailPrefix
  SailReadOnly SailSingle SailStage SailDescriptor SailLabels SailGpr.
Import Defs.
Open Scope Z.

Lemma carry A B rs (m goal:Mon A) (k:A -> Mon B) :
  reaches rs goal m -> reaches rs (goal >>= k) (m >>= k).
Proof.
  intro H. induction H; [apply Here|now apply Consult|now apply Decide].
Qed.

Definition dest rs := add_vec (register_lookup R1 rs) (Ox"0000000000000058").
Definition site_rest rs d : M unit :=
  single_write (dest rs) d (register_lookup R0 rs) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition site_request initial rs (m:Mon unit) :=
  rs = initial /\ exists d, descriptor_ok MemOp_STORE d /\ m = site_rest rs d.

Lemma undef_memop rs : reads rs (fun _ => True) (undefined_MemOp tt).
Proof. unfold undefined_MemOp. apply pick_present. Qed.
Lemma base_read rs : reads rs (fun v => v = register_lookup R1 rs) (X_read 1 64).
Proof. apply Lookup. apply Returns. apply subrange_full_64. Qed.

Lemma serve rs :
  user_branch rs -> labels rs ->
  SailAccess.aligned_write rs (dest rs) ->
  stage (site_request rs) rs set_site nil.
Proof.
  intros U L Al. unfold set_site.
  eapply stage_bind; [apply undef_memop|]. intros ? _.
  eapply stage_bind; [apply undef_flag|]. intros ? _.
  eapply stage_bind; [apply undef_constraint|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect.
  assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E).
  rewrite EL. eapply stage_bind; [exact (descriptor rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [apply base_read|]. intros base ->.
  apply Inspect. rewrite subrange_full_64.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry.
    exact (Al d (register_lookup R0 rs) (proj1 D)).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions carry.
Print Assumptions undef_memop.
Print Assumptions base_read.
Print Assumptions serve.
