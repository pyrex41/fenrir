(* Return from the location helper with the actual post-store registers. *)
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
Require Import SaveToSite SailRange SailWalkFull SailStore.
Require Import SiteReady SiteDecode SiteWrite.
Require Import SiteExecution SiteWalk.
Require Import SailGuarded SailReturnSafe.
Require Import HelperReturn.
Require Import HelperBytes PlainLoad SampleReload Reload ReloadPair.
Require Import DecodedReload.
Require Import ReporterReturn.
Lemma caller_ready z last :
  ready_at z -> register_lookup _PC z = Ox"0000000000102B00" ->
  register_lookup __ThisInstrEnc z = __A64 ->
  finish_report z last ->
  ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
  register_lookup _PC last = Ox"0000000000102A48" /\
  register_lookup R1 last = Ox"0000000000000001".
Proof.
  intros R P E H.
  pose proof (proj2 (final_return _ R P E) _ H) as (PC&_&Flag&_).
  assert (Ready:ready_at (pc_next (restored_state z))).
  { unfold pc_next,restored_state,popped,clear_guard,mark_pair,reset.
    preserve_ready. exact R. }
  assert (Enc:register_lookup __ThisInstrEnc (pc_next (restored_state z)) = __A64).
  { unfold pc_next,restored_state,popped,clear_guard,mark_pair,reset. simplify_regs. exact E. }
  assert (Next:register_lookup _PC (pc_next (restored_state z)) = Ox"0000000000102B04").
  { unfold pc_next,restored_state,popped,clear_guard,mark_pair,reset.
    simplify_regs. rewrite P. reflexivity. }
  assert (O:ordinary (pc_next (restored_state z))).
  { destruct (proj1 (proj1 Ready)) as (U&F).
    split;[exact U|]. split;[exact F|].
    unfold pc_next,restored_state,popped. simplify_regs. reflexivity. }
  apply (final_fragment _ _ O Next Enc) in H. subst last.
  split.
  - unfold returned,reset,clear_branch. preserve_ready. exact Ready.
  - split;[|now split]. unfold returned,reset,clear_branch. simplify_regs. exact Enc.
Qed.
Print Assumptions caller_ready.
