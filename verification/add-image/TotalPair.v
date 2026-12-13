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
Require Import CleanModel.
Require Import RunningFields RunningProfile.
Require Import TotalEffects CheckedWitness.
Require Import TotalWord DerivedPair ReachedPair.

Definition pair_effects rs :=
  let p := down (sp rs) in
  List.app (List.app (word_effects (low_at p) (register_lookup R1 rs))
    (word_effects (high_at p) (register_lookup R30 rs))) (cons (Changed (Name SP_EL0)) nil).

Lemma all_words l rs ram d :
  fields rs -> plain_gpr MemOp_STORE d ->
  let p := down (sp rs) in let t := clear_guard rs in
  word_ok l (uint (low_at p)) (uint (register_lookup R1 rs)) ->
  word_ok l (uint (high_at p)) (uint (register_lookup R30 rs)) ->
  walk_ready rs (low_at p) d -> walk_ready t (high_at p) d ->
  identity_ok (low_at p) -> identity_ok (high_at p) ->
  clean_checks rs d ->
  total l (fun q => q) d (register_set SP_EL0 p t)
    (saved_ram (fun q => q) rs ram) tt rs ram (save_rest rs d) (pair_effects rs).
Proof.
  intros F D p t W1 W2 L H I J (DL&DH).
  destruct (valid_fields _ F) as (_&P&_).
  destruct (valid_fields _ (cleared_fields _ F)) as (SP&P'&Q&A).
  pose proof (total_word l rs ram _ d _ P Q (aligned_word _ _ _ W1) W1 L I DL) as First.
  set (mid:=place (fun q => q) ram (uint (low_at p)) (uint (register_lookup R1 rs))).
  pose proof (total_word l t mid (high_at p) d (register_lookup R30 rs) P') as Second.
  unfold t in Second. rewrite clear_twice in Second.
  specialize (Second Q (aligned_word _ _ _ W2) W2 H J DH).
  unfold save_rest,bind0,pair_effects.
  eapply total_resume3 with (es:=List.app (word_effects (low_at p) (register_lookup R1 rs))
    (word_effects (high_at p) (register_lookup R30 rs))) (suffix:=cons (Changed (Name SP_EL0)) nil)
    (t:=t) (x:=tt) (mid:=saved_ram (fun q => q) rs ram).
  - eapply total_bind with (es:=word_effects (low_at p) (register_lookup R1 rs))
      (suffix:=word_effects (high_at p) (register_lookup R30 rs));[exact First|].
    eapply total_reaches;[exact (can_store _ _ A (aligned_word _ _ _ W2) d _ (proj1 (proj1 (proj1 D))))|].
    exact Second.
  - unfold sp0 in SP. apply ReadReg. fold t in SP,Q. rewrite SP.
    apply WriteReg. apply ReadReg. simplify_regs.
    rewrite (proj2 (proj2 Q)). apply Finished.
Qed.
Print Assumptions all_words.
