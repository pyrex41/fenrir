(* Progress and preservation across the four flag operations and return. *)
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
Require Import SailLegal Segment SpaceDecode SpaceArithmetic SpaceConditional SpaceReturn
  SpaceDispatch SpaceSlice SpaceCover DispatchPath SailReturnSafe.
Require Import SpacePath.
Require Import SpaceChain SegmentBind.
Require Import SpaceCall SpaceSequence.

Lemma space_call_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000101E94" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (strict call_writes) space_call_word rs last <->
   last = space_call_state (clear_branch rs)).
Proof.
  intros D P E.
  rewrite (fragment_step _ _ _ _ (space_call_state (clear_branch rs))).
  - unfold pc_after,space_call_state. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply space_call_safe;[unfold direct,user_branch|];
      unfold clear_branch; simplify_regs;assumption.
  - intros pc s. apply space_call_step;[unfold direct,user_branch|];
      unfold clear_branch; simplify_regs;assumption.
  - unfold space_call_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions space_call_iff.

Theorem space_invoke rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E94" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R0 rs = Ox"0000000000000020" ->
  progresses regstate (cons (fragment (strict call_writes) space_call_word) space_ops)
    (fun t =>
       linked_space 32 = Some (uint (register_lookup R0 t)) /\
       (exists out last, whitespace_path t ram out last) /\
       forall out last, whitespace_path t ram out last ->
         out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out)
    rs.
Proof.
  intros R P E X.
  eapply segment_step with (result:=space_call_state (clear_branch rs)).
  - intro s. exact (space_call_iff rs s (proj1 (proj1 R)) P E).
  - apply space_to_setter.
    + unfold space_at,space_call_state,reset,clear_branch.
      split;[preserve_ready;exact R|]. simplify_regs. split;[reflexivity|].
      split;[exact E|reflexivity].
    + unfold space_call_state,reset,clear_branch. simplify_regs. exact X.
Qed.
Print Assumptions space_invoke.
