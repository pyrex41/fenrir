(* From the whitespace classifier return to the quiet option return. *)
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
Require Import ReporterReturn DiagnosticBytes Loaded.
Require Import WrapperSelect AfterReport.
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Require Import PrefixOutput ConsoleWords ConsoleMoves ConsoleJump ConsoleRoute WriteNumber.
Require Import WriteRequest.
Require Import HostReply ConsoleReturn.
Require Import PrefixRequest HostReturn.

Require Import LocationPage PrefixDelivered.

Require Import ReadWord SailReceive.

Require Import LocationRead.
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import LevelWord LevelStore.
Require Import IssueLevel ByteWrite StoreReturn QuietMemory FourWrite.
Require Import LevelStage OptionReturn SailGuarded SetterProjection QuietSetter.
Require Import AfterLevel SetterPath SetterPage SetterCall QuietMove.
Require Import LevelExecution DispatchWords ScanBranch.
Definition whitespace_path rs ram out last :=
  exists mid entry,
    dispatch_decide_again (test_byte (register_lookup R0 rs)) rs mid /\
    cursor_bump mid entry /\ setter_execution entry ram out last.

Theorem whitespace_exact rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  test_byte (register_lookup R0 rs) = true ->
  (exists out last, whitespace_path rs ram out last) /\
  forall out last, whitespace_path rs ram out last ->
    out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out.
Proof.
  intros R P E T. unfold whitespace_path. rewrite T.
  set (mid := pc_after (dispatch_result true (clear_branch rs))).
  set (entry := pc_next (cursor_bumped (clear_branch mid))).
  assert (D:forall s, dispatch_decide_again true rs s <-> s = mid).
  { intro s. apply dispatch_decide_iff;[exact (proj1 (proj1 (proj2 R)))|exact P|exact E|exact T]. }
  assert (M:register_lookup _PC mid = Ox"0000000000101EA4" /\
    register_lookup __ThisInstrEnc mid = __A64 /\ ready_at mid).
  { unfold mid,pc_after,dispatch_result,reset,clear_branch. simplify_regs.
    split;[reflexivity|]. split;[exact E|]. preserve_ready. exact R. }
  destruct M as (MP&ME&MR).
  assert (B:forall s, cursor_bump mid s <-> s = entry).
  { intro s. apply cursor_bump_iff;assumption. }
  assert (A:ready_at entry /\ register_lookup _PC entry = Ox"0000000000101EA8" /\
    register_lookup __ThisInstrEnc entry = __A64).
  { unfold entry,pc_next,cursor_bumped,reset,clear_branch.
    split;[preserve_ready;exact MR|]. simplify_regs. rewrite MP. now split. }
  destruct A as (AR&AP&AE).
  destruct (setter_execution_exact entry ram AR AP AE) as ((out&last&H)&All).
  split.
  - exists out,last,mid,entry. split;[apply D;reflexivity|].
    split;[apply B;reflexivity|exact H].
  - intros m t (x&y&X&Y&Run). apply D in X. subst x. apply B in Y. subst y.
    exact (All m t Run).
Qed.
Print Assumptions whitespace_exact.
