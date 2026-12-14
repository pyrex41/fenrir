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
Definition parser_head (count ptr prev:mword 64) rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup R6 rs = count /\ register_lookup R2 rs = ptr /\
  register_lookup R0 rs = prev /\ register_lookup _PC rs = Ox"0000000000102A08".

Definition digit_ready (count ptr prev:mword 64) rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup R6 rs = count /\ register_lookup R2 rs = ptr /\
  register_lookup R1 rs = prev /\ register_lookup R0 rs = Ox"0000000000000000" /\
  register_lookup R3 rs = Ox"0000000000000040" /\
  register_lookup _PC rs = Ox"0000000000102A14" /\ fetched rs (wrapper_word 7).

Definition operand_setup := (setup_4 :: setup_5 :: setup_6 :: nil)%list.
Definition pair_setup := (setup_2 :: setup_3 :: nil)%list.
Ltac expand_counts :=
  unfold after_2,after_3,after_4,after_5,after_6,pc_next,
    set_PairCount,set_ClearValue,with_buffer,set_BitCount,reset,clear_branch.
Ltac counter_step lemma P E :=
  eapply segment_step;[intro t;apply lemma;
    [expand_counts;simplify_regs;rewrite P;reflexivity|expand_counts;simplify_regs;exact E]|].

Lemma setup_operand count ptr prev rs :
  parser_head count ptr prev rs ->
  progresses regstate operand_setup (digit_ready count ptr prev) rs.
Proof.
  intros (R&E&S&N&B&A&P). unfold operand_setup.
  eapply segment_step;[intro t;apply setup_4_iff;assumption|].
  counter_step setup_5_iff P E. counter_step setup_6_iff P E.
  change (digit_ready count ptr prev (after_6 (after_5 (after_4 rs)))).
  unfold digit_ready. expand_counts. split;[preserve_ready;exact R|].
  unfold sp,fetched. simplify_regs. rewrite P.
  split;[exact E|]. split;[exact S|]. split;[exact N|]. split;[exact B|].
  split;[exact A|]. vm_compute. now repeat split.
Qed.

Lemma setup_pair rs :
  command_ready rs ->
  progresses regstate pair_setup
    (parser_head (Ox"0000000000000002") cmd_pointer (Ox"0000000000000000")) rs.
Proof.
  intros (R&E&S&B&P&F). unfold pair_setup.
  eapply segment_step;[intro t;apply setup_2_iff;assumption|].
  counter_step setup_3_iff P E.
  cbn [progresses]. unfold parser_head. expand_counts. split;[preserve_ready;exact R|].
  unfold sp. simplify_regs. rewrite P.
  split;[exact E|]. split;[exact S|]. split;[reflexivity|]. split;[exact B|].
  split;reflexivity.
Qed.
Print Assumptions setup_operand.
Print Assumptions setup_pair.
