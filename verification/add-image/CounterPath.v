(* Decode the five counter and accumulator instructions at their linked addresses. *)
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
Require Import InputRead InputStage.
Require Import InputFinish EntryParser ScanEntry CallerRead.
Require Import InputAdvance ConsoleWords ConsoleMoves PairCount ClearValue BitCount.

Require Import Segment CounterSteps.
Require Import CounterReady SegmentBind InputPath InputDecode.
Definition counter_path := (pair_setup ++ operand_setup)%list.
Definition first_digit := digit_ready (Ox"0000000000000002") cmd_pointer (Ox"0000000000000000").
Theorem counters_to_digit rs :
  command_ready rs -> progresses regstate counter_path first_digit rs.
Proof.
  intro Cmd. unfold counter_path. eapply segment_bind;[exact (setup_pair _ Cmd)|].
  intros t Ready. exact (setup_operand _ _ _ t Ready).
Qed.

Theorem second_operand ptr previous rs :
  parser_head (Ox"0000000000000001") ptr previous rs ->
  progresses regstate operand_setup
    (digit_ready (Ox"0000000000000001") ptr previous) rs.
Proof. apply setup_operand. Qed.

Theorem input_to_digit ram rs :
  parser_ready rs -> points_to_input ram ->
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    stage (fun s m => command_read ram (mark_pair 630 z) s m /\ to_command s /\
      forall u, increment (input_loaded s) u ->
        progresses regstate counter_path first_digit u)
      (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 1))
      (cons (Name SEE) nil).
Proof.
  intros R Bytes. destruct (input_access _ _ R Bytes) as (Start&Read).
  split;[exact Start|]. intros z H. eapply refine_stage;[exact (Read z H)|].
  intros s m (Access&Next). split;[exact Access|]. split;[exact Next|].
  intros u Advance. exact (counters_to_digit u (proj2 Next u Advance)).
Qed.
Print Assumptions counters_to_digit.
Print Assumptions second_operand.
Print Assumptions input_to_digit.
