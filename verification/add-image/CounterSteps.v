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

Definition setup_2 := fragment (ranged (page_writes (Name R6))) (wrapper_word 2).
Definition after_2 rs := pc_next (set_PairCount (clear_branch rs)).
Lemma setup_2_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A00" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setup_2 rs last <-> last = after_2 rs).
Proof.
  intros P E. unfold setup_2,after_2.
  rewrite (fragment_step _ _ _ _ (set_PairCount (clear_branch rs))).
  - unfold pc_after,set_PairCount,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply safe_PairCount.
  - intros pc s. apply step_PairCount.
  - unfold set_PairCount,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setup_2_iff.

Definition setup_3 := fragment (ranged (page_writes (Name R0))) (wrapper_word 3).
Definition after_3 rs := pc_next (set_ClearValue (clear_branch rs)).
Lemma setup_3_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A04" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setup_3 rs last <-> last = after_3 rs).
Proof.
  intros P E. unfold setup_3,after_3.
  rewrite (fragment_step _ _ _ _ (set_ClearValue (clear_branch rs))).
  - unfold pc_after,set_ClearValue,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply safe_ClearValue.
  - intros pc s. apply step_ClearValue.
  - unfold set_ClearValue,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setup_3_iff.

Definition setup_4 := fragment (ranged (page_writes (Name R1))) (wrapper_word 4).
Definition after_4 rs := pc_next (with_buffer (clear_branch rs)).
Lemma setup_4_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A08" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setup_4 rs last <-> last = after_4 rs).
Proof.
  intros P E. unfold setup_4,after_4.
  rewrite (fragment_step _ _ _ _ (with_buffer (clear_branch rs))).
  - unfold pc_after,with_buffer,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. replace (wrapper_word 4) with (console_word 1) by reflexivity. apply buffer_safe.
  - intros pc s. replace (wrapper_word 4) with (console_word 1) by reflexivity. apply buffer_step.
  - unfold with_buffer,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setup_4_iff.

Definition setup_5 := fragment (ranged (page_writes (Name R0))) (wrapper_word 5).
Definition after_5 rs := pc_next (set_ClearValue (clear_branch rs)).
Lemma setup_5_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A0C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setup_5 rs last <-> last = after_5 rs).
Proof.
  intros P E. unfold setup_5,after_5.
  rewrite (fragment_step _ _ _ _ (set_ClearValue (clear_branch rs))).
  - unfold pc_after,set_ClearValue,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. replace (wrapper_word 5) with (wrapper_word 3) by reflexivity. apply safe_ClearValue.
  - intros pc s. replace (wrapper_word 5) with (wrapper_word 3) by reflexivity. apply step_ClearValue.
  - unfold set_ClearValue,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setup_5_iff.

Definition setup_6 := fragment (ranged (page_writes (Name R3))) (wrapper_word 6).
Definition after_6 rs := pc_next (set_BitCount (clear_branch rs)).
Lemma setup_6_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A10" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (setup_6 rs last <-> last = after_6 rs).
Proof.
  intros P E. unfold setup_6,after_6.
  rewrite (fragment_step _ _ _ _ (set_BitCount (clear_branch rs))).
  - unfold pc_after,set_BitCount,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply safe_BitCount.
  - intros pc s. apply step_BitCount.
  - unfold set_BitCount,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions setup_6_iff.
