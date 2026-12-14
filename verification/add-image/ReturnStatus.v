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
Require Import ReporterReturn DiagnosticBytes Loaded.
Require Import WrapperSelect AfterReport.
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Require Import PrefixOutput ConsoleWords ConsoleMoves ConsoleJump ConsoleRoute WriteNumber.
Require Import WriteRequest.
Require Import HostReply ConsoleReturn.
Require Import PrefixRequest HostReturn.

Require Import LocationPage PrefixDelivered.

Require Import ReadWord SailReceive.

Require Import LocationRead LocationStage.
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import CallerDecode RuntimeReturn OverflowStatus SiteDelivery.
Definition status_is (code:mword 64) last :=
  register_lookup _PC last = runtime_link /\
  register_lookup R0 last = code /\
  sp last = Ox"0000000000140000".
Definition returns_status code s :=
  let loaded := caller_loaded s runtime_link in
  (exists u, increment loaded u) /\
  forall u, increment loaded u ->
    (exists last, runtime_return u last) /\
    forall last, runtime_return u last -> status_is code last.

Lemma advance_with_status (code:mword 64) rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = caller_slot -> register_lookup _PC rs = Ox"0000000000102AB4" ->
  register_lookup R0 rs = code ->
  returns_status code (mark_pair 628 (clear_branch rs)).
Proof.
  intros R E Stack P Status.
  set (s := caller_loaded (mark_pair 628 (clear_branch rs)) runtime_link).
  assert (Enc:register_lookup __ThisInstrEnc s = __A64).
  { unfold s,caller_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. exact E. }
  assert (K:forall u, increment s u <-> u = pc_next s).
  { intro u. rewrite (move_pc _ _ Enc). unfold pc_after,s,caller_loaded,clear_guard,
      mark_pair,reset,clear_branch. simplify_regs. reflexivity. }
  change ((exists u, increment s u) /\ forall u, increment s u ->
    (exists last, runtime_return u last) /\ forall last, runtime_return u last -> status_is code last).
  split;[eexists;apply K;reflexivity|]. intros u H. apply K in H. subst u.
  assert (D:direct (pc_next s)).
  { assert (A:ready_at (pc_next s)).
    { unfold pc_next,s,caller_loaded,clear_guard,mark_pair,reset,clear_branch. preserve_ready. exact R. }
    exact (proj1 (proj1 A)). }
  assert (Q:register_lookup _PC (pc_next s) = Ox"0000000000102AB8").
  { unfold pc_next,s,caller_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. rewrite P. reflexivity. }
  assert (L:register_lookup R30 (pc_next s) = runtime_link)
    by (unfold pc_next,s,caller_loaded;simplify_regs;reflexivity).
  assert (A:register_lookup __ThisInstrEnc (pc_next s) = __A64)
    by (unfold pc_next;simplify_regs;exact Enc).
  pose proof (fun last => runtime_return_iff _ last D L Q A) as Run.
  split;[eexists;apply Run;reflexivity|]. intros last Step. apply Run in Step. subst last.
  unfold status_is,runtime_back,pc_next,s,caller_loaded,clear_guard,mark_pair,reset,clear_branch,sp.
  simplify_regs. split;[reflexivity|]. split;[exact Status|]. unfold sp in Stack. rewrite Stack. reflexivity.
Qed.
Print Assumptions advance_with_status.
