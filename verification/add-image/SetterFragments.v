(* From matched quiet option to the setter return under the RAM reply policy. *)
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
Definition setter_tail rs ram :=
  fetched rs level_word /\
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    let op := __DecodeA64 (uint (register_lookup _PC rs)) level_word in
    stage (level_event ram (mark_pair 648 z)) (reset z) op
      (cons (Name SEE) (cons (Name InGuardedPage) nil)) /\
    sexec (reset z) op (level_done rs) tt /\
    (exists u, increment (level_done rs) u) /\
    forall u, increment (level_done rs) u ->
      (exists last, OptionReturn.option_return u last) /\
      forall last, OptionReturn.option_return u last ->
        project_setup last (set_level ram 0) = QuietSetter.option_return (set_level ram 0).

Lemma tail_ready rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101D84" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup R1 rs = Ox"0000000000107000" ->
  register_lookup R30 rs = option_link -> setter_tail rs ram.
Proof.
  intros R P E Z B L. split;[unfold fetched;rewrite P;vm_compute;reflexivity|].
  split;[eexists;apply clear_step;reflexivity|].
  intros z Step op. apply clear_step in Step. subst z.
  assert (A:ready_at (clear_branch rs)) by (unfold clear_branch;preserve_ready;exact R).
  assert (Zero:register_lookup R0 (clear_branch rs) = Ox"0000000000000000")
    by (unfold clear_branch;simplify_regs;exact Z).
  assert (Page:register_lookup R1 (clear_branch rs) = Ox"0000000000107000")
    by (unfold clear_branch;simplify_regs;exact B).
  split;[exact (decoded_level _ ram _ A Zero Page)|].
  split;[exact (level_run _ ram _ A Zero Page)|exact (after_level rs ram R P E Z B L)].
Qed.
Print Assumptions tail_ready.

Theorem setter_fragments rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists mid, setter_path rs mid) /\
  forall mid, setter_path rs mid ->
    (exists last, page_fragment mid last) /\
    forall last, page_fragment mid last -> setter_tail last ram.
Proof.
  intros R P E. pose proof (proj1 (proj1 R)) as D.
  destruct (setter_projection rs ram D P E) as (Run&All).
  split;[exact Run|]. intros mid H. split;[exact (proj1 (All mid H))|].
  apply (setter_path_iff _ _ D P E) in H. subst mid.
  assert (PC:register_lookup _PC (quiet_called rs) = Ox"0000000000101D80")
    by (expand_quiet;reflexivity).
  assert (Enc:register_lookup __ThisInstrEnc (quiet_called rs) = __A64)
    by (expand_quiet;exact E).
  intros last Step. apply (setter_page_iff _ _ PC Enc) in Step. subst last.
  apply tail_ready.
  - unfold setter_page_state,setter_reg,quiet_called,quiet_zero,pc_next,setter_call_state,set_QuietMove,reset,clear_branch.
    preserve_ready. exact R.
  - unfold setter_page_state,setter_reg. expand_quiet. reflexivity.
  - unfold setter_page_state,setter_reg. expand_quiet. exact E.
  - unfold setter_page_state,setter_reg. expand_quiet. reflexivity.
  - unfold setter_page_state,setter_reg. expand_quiet. reflexivity.
  - unfold setter_page_state,setter_reg. expand_quiet. reflexivity.
Qed.
Print Assumptions setter_fragments.
