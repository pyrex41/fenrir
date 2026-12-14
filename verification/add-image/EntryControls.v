(* The wrapper stores the runtime link before parsing the two operands. *)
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

Require Import LocationRead LocationStage.
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import EntryWord RuntimeReturn.
Require Import EntryMemory EntryStage.
Require Import CallerBytes.
(* A different word cannot satisfy the saved-link premise. *)
Lemma different_link ram value :
  0 <= value < modulus -> value <> uint runtime_link ->
  load 8 (store 8 ram (uint caller_slot) value) (uint caller_slot) <> uint runtime_link.
Proof.
  intros Bounds Different. rewrite readback;[exact Different|exact Bounds].
Qed.
(* Dropping the save or writing to the adjacent word can preserve stale bytes. *)
Lemma stale_link ram :
  load 8 ram (uint caller_slot) <> uint runtime_link ->
  load 8 (store 8 ram (uint caller_slot - 8) (uint runtime_link))
    (uint caller_slot) <> uint runtime_link.
Proof.
  intro Stale. rewrite (CallerBytes.load_preserved_range 8 ram);[exact Stale|].
  intros q Q. apply unchanged. right. lia.
Qed.
Lemma blank_stack :
  let empty : memory := fun _ => 0 in
  load 8 empty (uint caller_slot) <> uint runtime_link /\
  load 8 (link_ram empty) (uint caller_slot) = uint runtime_link.
Proof.
  intro empty. split;[vm_compute;discriminate|exact (proj1 (saved_link_bytes empty))].
Qed.
Print Assumptions different_link.
Print Assumptions stale_link.
Print Assumptions blank_stack.
