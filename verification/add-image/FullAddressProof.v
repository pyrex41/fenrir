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
Require Import SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.
Require Import SailRegime SailWidth SailInitWidth SailEntryWidth SailWidthCase
  SailSaveStage SailArithmetic FrameBytes.
Require Import SailCandidate SailWalkRequest.
Require Import SailWalkSave SailBoundaries SailRam SailParameters SailStageOne SailBlankAddress.
Require Import TagIdentity SailAlignmentCheck.

Require Import SailPosted.
Require Import CheckedOutput.

Lemma stage_sequence A B rs P Q (m:Mon A) (k:A -> Mon B) before after :
  stage P rs m before ->
  (forall s rest, P s rest -> stage Q s (rest >>= k) after) ->
  stage Q rs (m >>= k) (List.app before after).
Proof.
  intros S K. induction S.
  - now apply K.
  - now apply Inspect.
  - now apply Update.
  - apply Resolve; auto.
Qed.

Definition walk_for op rs p d :=
  reads rs (fun w => S1TTWParams_tgx w = TGx_4KB)
    (AArch64_GetS1TTWParams Regime_EL10 (AccessDescriptor_ss d) p) /\
  route_ready rs /\ width rs = 56 /\ plain_gpr op d /\ stable_tag p /\
  (forall b k t, is_zero_subrange p (AArch64_AddrTop b k t) 56 = true).

Definition walk_ready := walk_for MemOp_STORE.

Definition returned_address rs p s (m:Mon AddressDescriptor) :=
  s = clear_guard rs /\ exists a, good_address p a /\ m = returnM a.

Lemma full_address op rs p d :
  walk_for op rs p d ->
  stage (returned_address rs p) rs (AArch64_FullTranslate p d true)
    (cons (Name InGuardedPage) nil).
Proof.
  intros (R&Route&W&D&T&Size).
  assert (Next:route_ready (clear_guard rs)).
  { unfold route_ready,user_branch,labels,translation_fields,clear_guard.
    simplify_regs. exact Route. }
  pose proof Route as (U&L&_).
  pose proof D as (((G&E&_)&Realm)&_).
  unfold AArch64_FullTranslate.
  eapply stage_bind;[apply undef_flag|]. intros ? _.
  rewrite E. eapply stage_bind;[exact (regime _ U L)|]. intros r ->.
  eapply stage_bind;[apply starts_clean|]. intros f F.
  eapply stage_bind;[apply any_address|]. intros unused _.
  eapply stage_sequence with (before:=nil) (after:=cons (Name InGuardedPage) nil);[exact (disabled_path _ _ _ f Route G)|].
  intros s rest (->&->).
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
    [exact (checked_prefix _ _ _ f R Next W D F T Size)|].
  intros s rest (->&fault&addr&C&A&->).
  destruct Next as (U'&L'&Fields&_).
  pose proof (no_second_stage _ U' L' Fields) as N.
  match goal with |- stage _ _ (_ >>= ?k) _ => change (stage (returned_address rs p) (clear_guard rs) (k (fault,addr)) nil) end. cbv beta iota zeta. rewrite C.
  eapply stage_bind;[exact N|]. intros b ->.
  destruct (AccessDescriptor_ss d); try contradiction.
  all:
    eapply stage_bind; [exact N|]; intros b ->;
    apply Stop; split; [reflexivity|]; exists addr; now split.
Qed.
Print Assumptions full_address.
