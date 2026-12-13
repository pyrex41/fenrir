(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.
Require Import BuriArm.BuriArmDecode SailCall SailTransfer SailStackPath SailAccess SailLabels SailGpr SailStage SailIssue.
Require Import BuriArm.BuriArmSeq BuriArm.BuriArmAdds SailSingle SailDescriptor SailPrefix.

Definition save_rest rs d : M unit :=
  let p := down (sp rs) in
  (single_write (add_vec_int p 0) d (register_lookup R1 rs) >>
   Mem_set (add_vec_int p 8) 8 d (register_lookup R30 rs)) >>
  (returnM p >>= fun ptr => SP_set ptr) >>
  read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Definition stack_request (op:MemOp) (tail:regstate -> AccessDescriptor -> M unit)
    initial rs (m:Mon unit) :=
  rs = initial /\ exists d, descriptor_ok op d /\ m = tail rs d.

Lemma check_and_select rs : inputs_ok rs ->
  reads rs (fun p => p = sp rs) (CheckSPAlignment tt >> SP_read tt).
Proof.
  intros (A&B&_). unfold bind0. eapply reads_bind; [exact A|]. intros ? _. exact B.
Qed.

Lemma save_first rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs ->
  aligned_write rs (add_vec_int (down (sp rs)) 0) ->
  stage (stack_request MemOp_STORE save_rest rs) rs push nil.
Proof.
  intros U L H (_&F) W.
  unfold push.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (descriptor rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite subrange_full_64. apply Inspect. rewrite subrange_full_64.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. exact (W d (register_lookup R1 rs) (proj1 D)).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions check_and_select.
Print Assumptions save_first.

Definition load_rest rs d : M unit :=
  let p := sp rs in
  ((single_read (add_vec_int p 0) d >>= fun x =>
    Mem_read (add_vec_int p 8) 8 d >>= fun y => returnM (x,y)) >>= fun '(x,y) =>
   returnM (x,y) >>= fun '(a,b) => X_set 1 64 a >> X_set 30 64 b) >>
  (returnM (add_vec p (Ox"0000000000000010")) >>= fun ptr => SP_set ptr) >>
  read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Lemma load_first rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs ->
  aligned_read rs (add_vec_int (sp rs) 0) ->
  stage (stack_request MemOp_LOAD load_rest rs) rs pop nil.
Proof.
  intros U L H (_&F) W.
  unfold pop.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (descriptor rs MemOp_LOAD U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. apply carry. exact (W d (proj1 D)).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.
Print Assumptions load_first.
