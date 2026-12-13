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
Require Import TotalPair PlainSave.
Require Import TotalSample TraceBytes.
Require Import SaveToSite SiteWalk SailStore.
Definition site_result l ram t s m :=
  s = t /\ exists d, plain_gpr MemOp_STORE d /\ m = site_rest t d /\
  total l (fun q => q) d (clear_guard t) (write_site ram t) tt t ram m
    (word_effects (dest t) (register_lookup R0 t)).

Lemma total_site l ram rs d :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  uint (dest rs) = Image.slot -> uint (register_lookup R0 rs) = Image.message ->
  total l (fun q => q) d (clear_guard rs) (write_site ram rs) tt rs ram
    (site_rest rs d) (word_effects (dest rs) (register_lookup R0 rs)).
Proof.
  intros R D V M. pose proof (slot_walk _ _ _ R D V) as W.
  pose proof (ready_clear _ R) as (F&Route&Run&_).
  destruct R as (B&_).
  destruct (valid_fields _ B) as (_&P&_).
  destruct (valid_fields _ F) as (_&_&Q&_).
  assert (O:word_ok l (uint (dest rs)) (uint (register_lookup R0 rs))).
  { rewrite V,M. apply slot_ok. }
  pose proof (clean_for_all_addresses _ _ D (running_profile _ Route Run) (dest rs)) as C.
  destruct (slot_facts _ V) as (_&_&I&_).
  pose proof (total_word l rs ram _ d _ P Q (aligned_word _ _ _ O) O W I C) as Word.
  unfold site_rest,bind0.
  eapply total_resume3 with (es:=word_effects (dest rs) (register_lookup R0 rs)) (suffix:=nil).
  - exact Word.
  - apply ReadReg. rewrite (proj2 (proj2 Q)). apply Finished.
Qed.
Print Assumptions total_site.
