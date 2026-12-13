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
Require Import SailStageOne SailParameters SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.

(* Keep the field proved by the actual descriptor producer through decode.
   This avoids demanding a translation for descriptors it cannot issue. *)
Require Import SailAlignmentCheck.
Definition plain_selected_save initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_STORE d /\ m = save_rest rs d.

Lemma save_selected_plain rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs -> aligned_write rs (add_vec_int (down (sp rs)) 0) ->
  stage (plain_selected_save rs) rs push nil.
Proof.
  intros U L H (_&F) W.
  unfold push.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (plain_access rs MemOp_STORE U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite subrange_full_64. apply Inspect. rewrite subrange_full_64.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. exact (W d (register_lookup R1 rs) (proj1 (proj1 (proj1 D)))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.

Definition routed_plain_save rs :=
  stage (plain_selected_save (mark_pair 616 rs)) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).

Lemma decoded_plain rs : stack_ready rs ->
  IsAligned__1 (add_vec_int (down (sp rs)) 0) 8 = true -> routed_plain_save rs.
Proof.
  intros H A. destruct (mark_ready 616 _ H) as (U&L&I&F&R&P).
  unfold routed_plain_save. rewrite push_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update. apply save_selected_plain;[exact U|exact L|exact I|exact F|].
  apply can_store; [exact R|]. fold (mark_pair 616 rs). now rewrite P.
Qed.
Print Assumptions decoded_plain.
