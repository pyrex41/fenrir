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
Definition space_ops : list (transition regstate) :=
  cons (fragment (ranged flag_writes) (Ox"7100801F"))
  (cons (fragment (ranged (page_writes (Name R0))) (Ox"51002400"))
  (cons (fragment (ranged flag_writes) (Ox"7A441800"))
  (cons (fragment (ranged (page_writes (Name R0))) (Ox"1A9F87E0"))
  (cons space_return nil)))).

Definition space_at (p:mword 64) rs :=
  ready_at rs /\ register_lookup _PC rs = p /\
  register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup R30 rs = space_link.

Lemma flags_ready rs f : ready_at rs -> ready_at (write_flags rs f).
Proof.
  unfold write_flags. intro H. expand_ready. simplify_regs.
  unfold ready_at,fields,direct,setup,sp0,fixed_fields,route_ready,labels,mte_off,
    user_branch,translation_fields,running_fields,width in H.
  destruct (register_lookup PSTATE rs). exact H.
Qed.
Print Assumptions flags_ready.

Lemma fragment_progress rs w ws (output:regstate -> regstate) steps post :
  fetched rs w ->
  (forall pc, permitted (reset (clear_branch rs)) (__DecodeA64 pc w) ws) ->
  (forall pc t, sexec (reset (clear_branch rs)) (__DecodeA64 pc w) t tt <->
                t = output (clear_branch rs)) ->
  register_lookup __ThisInstrEnc (output (clear_branch rs)) = __A64 ->
  progresses regstate steps post (pc_after (output (clear_branch rs))) ->
  progresses regstate (cons (fragment (ranged ws) w) steps) post rs.
Proof.
  intros F W X E K. eapply segment_step;[|exact K].
  intro t. apply fragment_step;assumption.
Qed.
Print Assumptions fragment_progress.
