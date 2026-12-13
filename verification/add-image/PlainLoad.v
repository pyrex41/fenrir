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
Definition plain_selected_load initial rs (m:Mon unit) :=
  rs = initial /\ exists d, plain_gpr MemOp_LOAD d /\ m = load_rest rs d.

Lemma load_selected_plain rs :
  user_branch rs -> labels rs -> inputs_ok rs -> fixed_fields rs -> aligned_read rs (add_vec_int (sp rs) 0) ->
  stage (plain_selected_load rs) rs pop nil.
Proof.
  intros U L H (_&F) W.
  unfold pop.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. assert (EL:ProcState_EL (register_lookup PSTATE rs) = EL0)
    by (destruct U as (_&_&_&_&_&_&E&_);exact E). rewrite EL.
  eapply stage_bind; [exact (plain_access rs MemOp_LOAD U L)|]. intros d D.
  eapply stage_bind; [exact (check_and_select _ H)|]. intros p ->.
  apply Inspect. rewrite F.
  eapply stage_tail.
  - unfold bind0. apply carry. apply carry. apply carry. apply carry. exact (W d (proj1 (proj1 (proj1 D)))).
  - split; [reflexivity|]. exists d. split; [exact D|reflexivity].
Qed.

Definition routed_plain_load rs :=
  stage (plain_selected_load (mark_pair 609 rs)) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 12)) (cons (Name SEE) nil).

Lemma decoded_plain_load rs : stack_ready rs ->
  IsAligned__1 (add_vec_int (sp rs) 0) 8 = true -> routed_plain_load rs.
Proof.
  intros H A. destruct (mark_ready 609 _ H) as (U&L&I&F&R&P).
  unfold routed_plain_load. rewrite pop_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update. apply load_selected_plain;[exact U|exact L|exact I|exact F|].
  apply can_load; [exact R|]. fold (mark_pair 609 rs). now rewrite P.
Qed.
Print Assumptions decoded_plain_load.

Require Import SiteWalk SiteReady SailWidth SailGuardDelta.
Lemma reload_entry l x y rs :
  valid l x y -> ready_at rs -> sp rs = down (frame l) ->
  routed_plain_load rs /\ ready_at (mark_pair 609 rs) /\
  sp (mark_pair 609 rs) = down (frame l).
Proof.
  intros L R P. destruct (stack_checks _ _ _ L) as (_&A&_&B&_).
  destruct R as [F Rest]. destruct F as (D&S&Labels&M).
  split.
  - apply decoded_plain_load;[unfold stack_ready;rewrite P;split;[exact D|];split;[exact S|];now split|now rewrite P].
  - split.
    + unfold mark_pair,reset. preserve_ready. split;[|exact Rest].
      split;[exact D|]. split;[exact S|now split].
    + now rewrite mark_sp.
Qed.
Print Assumptions reload_entry.
