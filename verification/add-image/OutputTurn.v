(* One byte at the current command cursor. *)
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

Require Import FormatIssue ByteReply OutputRun ScanReply ByteWrite ResultStore.

Require Import StoreReturn FormatByte.
Require Import DecodeOutput.
Require Import PutCharacter Segment SegmentLift SegmentBind FormatReady OutputFrame OutputDigit.
Require Import CharacterWritten ShiftPath.
Require Import FormatBranch OutputDecision.
Definition more_digits n := negb (Nat.eqb n 0).
Definition format_pc n : mword 64 :=
  if more_digits n then Ox"0000000000102A54" else Ox"0000000000102A6C".

Lemma output_turn rs n :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A68" ->
  uint (register_lookup R2 rs) = Z.of_nat n ->
  progresses regstate (cons (output_again (more_digits n)) nil)
    (fun t => ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
       sp t = sp rs /\ register_lookup R0 t = register_lookup R0 rs /\
       register_lookup R2 t = register_lookup R2 rs /\
       register_lookup _PC t = format_pc n) rs.
Proof.
  intros R E P N.
  eapply segment_step.
  - intro t. exact (output_again_iff (more_digits n) rs t (proj1 (proj1 (proj2 R))) P E
      (test_remaining_correct _ n N)).
  - cbn [progresses]. unfold format_pc. destruct (more_digits n);
      unfold pc_after,format_result,clear_branch,reset; simplify_regs; split.
    all: try (unfold pc_next;preserve_ready;exact R).
    all: try (preserve_ready;exact R).
    all: unfold sp;try unfold pc_next;simplify_regs;try rewrite P;
      repeat first [assumption|split|reflexivity].
Qed.
Print Assumptions output_turn.
