(* Relate the decoded four-byte write to the local logging update. *)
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
Definition finish_level (m:Mon unit) : M unit :=
  m >> returnM tt >> read_reg SPESampleInFlight >>= fun flag =>
  if flag then SPESampleGeneralPurposeLoadStore tt else returnM tt.
Definition level_event ram initial s (m:Mon unit) :=
  s = clear_guard initial /\ exists d rest,
    plain_gpr MemOp_STORE d /\
    stores_four ram (set_level ram 0) cell_address d (Ox"00000000") rest /\
    m = finish_level rest /\ register_lookup SPESampleInFlight s = false.

Theorem decoded_level rs ram pc :
  ready_at rs -> register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup R1 rs = Ox"0000000000107000" ->
  stage (level_event ram (mark_pair 648 rs)) (reset rs)
    (__DecodeA64 pc level_word) (cons (Name SEE) (cons (Name InGuardedPage) nil)).
Proof.
  intros Ready Zero Page.
  eapply stage_then with (before:=cons (Name SEE) nil) (after:=cons (Name InGuardedPage) nil);
    [exact (issue_level rs pc Ready Zero Page)|].
  intros t m (->&d&D&->).
  assert (R:ready_at (mark_pair 648 rs)) by (unfold mark_pair,reset;preserve_ready;exact Ready).
  destruct (valid_fields _ (proj1 (ready_clear _ R))) as (_&_&(_&_&F)&_).
  unfold level_operation,bind0.
  eapply stage_three;[exact (level_store _ ram d R D)|].
  intros s rest (->&Store). split;[reflexivity|].
  exists d,rest. split;[exact D|]. split;[exact Store|]. split;[reflexivity|exact F].
Qed.
Print Assumptions decoded_level.
