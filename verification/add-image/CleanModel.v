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
Require Import TranslateChecked FullAddressProof SampleWalks SailGuardDelta
  SailPostState SailSequential SailBacking.
Require Import CleanCover SamplePair.

Definition enabled_bit rs :=
  eq_vec (_get_MDSCR_EL1_Type_MDE (register_lookup MDSCR_EL1 rs)) ('b"1").

Definition clean_profile rs :=
  exists (G H:bool -> Prop),
    reads rs G (AArch64_GenerateDebugExceptions tt) /\
    reads rs H (HaltOnBreakpointOrWatchpoint tt) /\
    forall g h, G g -> H h -> sufficient g (enabled_bit rs) h.

Lemma clean_for_all_addresses {op : MemOp} rs d :
  plain_gpr op d -> clean_profile rs ->
  forall p, reads rs (clean_fault d) (AArch64_CheckDebug p d 8).
Proof.
  intros (((Kind&_)&_)&_) (G&H&Gen&Halt&Cover) p.
  unfold AArch64_CheckDebug,undefined_SecurityState.
  discard_field. discard_field.
  eapply reads_bind;[apply starts_clean|]. intros f F.
  discard_field. rewrite Kind.
  eapply reads_bind with (P:=fun b => exists g, G g /\ b = andb g (enabled_bit rs)).
  { unfold and_boolM. eapply reads_bind;[exact Gen|]. intros g P.
    destruct g.
    - apply Lookup. apply Returns. exists true. now split.
    - apply Returns. exists false. now split. }
  intros b (g&U&->).
  eapply reads_bind;[exact Halt|]. intros h V.
  rewrite (proj1 (cover_exact _ _ _) (Cover g h U V)).
  apply Returns. exact F.
Qed.

Lemma profile_checks t d :
  plain_gpr MemOp_STORE d -> clean_profile (clear_guard t) -> clean_checks t d.
Proof.
  intros D C. split; apply (clean_for_all_addresses (op:=MemOp_STORE)); assumption.
Qed.
Print Assumptions clean_for_all_addresses.
Print Assumptions profile_checks.
Theorem profile_pair x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let mapping := (fun q : Z => q) in
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    let t := mark_pair 616 rs in let u := clear_guard t in
    forall d, plain_gpr MemOp_STORE d -> clean_profile u ->
      linked_steps l mapping t ram d u u (saved_ram mapping t ram) /\
      sexec t (save_rest t d) (register_set SP_EL0 (down (sp t)) u) tt.
Proof.
  intros X Y O l mapping path.
  destruct (sample_pair x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T t u d D C.
  exact (B rs T d D (profile_checks t d D C)).
Qed.
Print Assumptions profile_pair.
