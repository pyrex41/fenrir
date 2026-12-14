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
From stdpp.bitvector Require Import definitions tactics.

Definition space_exit rs :=
  space_at (Ox"0000000000101E98") rs /\
  register_lookup R0 rs = Ox"0000000000000001".

Lemma space_fall rs : register_lookup __BranchTaken rs = false ->
  pc_after rs = pc_next rs.
Proof. intro H. unfold pc_after. now rewrite H. Qed.
Print Assumptions space_fall.

Ltac do_space endpoint safe effect P E :=
  eapply fragment_progress with (output:=endpoint);
  [ unfold fetched; rewrite P; vm_compute; reflexivity
  | intro pc; apply safe; unfold clear_branch; simplify_regs; assumption
  | intros pc t; apply effect; unfold clear_branch; simplify_regs; assumption
  | unfold endpoint,reset,clear_branch; try unfold write_flags; simplify_regs; exact E
  | unfold endpoint; rewrite space_fall by (unfold reset,clear_branch;try unfold write_flags;simplify_regs;reflexivity); unfold reset,clear_branch ].

Definition post_cmp rs :=
  space_at (Ox"0000000000101964") rs /\
  register_lookup R0 rs = Ox"0000000000000020" /\
  ProcState_Z (register_lookup PSTATE rs) = 'b"1".

Lemma cmp_progress rs :
  space_at (Ox"0000000000101960") rs ->
  register_lookup R0 rs = Ox"0000000000000020" ->
  progresses regstate (cons (fragment (ranged flag_writes) (Ox"7100801F")) nil) post_cmp rs.
Proof.
  intros (R&P&E&L) X. do_space cmp_space cmp_policy cmp_effect P E.
  cbn [progresses]. unfold post_cmp,pc_next. split.
  - unfold space_at. split;[preserve_ready; apply flags_ready; preserve_ready; exact R|]. unfold write_flags. simplify_regs.
    rewrite P. split;[reflexivity|now split].
  - unfold write_flags. simplify_regs. split;[exact X|]. destruct (register_lookup PSTATE rs). apply bv_eq;vm_compute;reflexivity.
Qed.
Print Assumptions cmp_progress.
