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
Require Import LevelStage OptionReturn SailGuarded SetterProjection QuietSetter.
Definition level_done rs := clear_guard (mark_pair 648 (clear_branch rs)).

Lemma level_run rs (ram:memory) pc :
  ready_at rs -> register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup R1 rs = Ox"0000000000107000" ->
  sexec (reset rs) (__DecodeA64 pc level_word) (clear_guard (mark_pair 648 rs)) tt.
Proof.
  intros R Z P. eapply stage_run;[exact (decoded_level rs ram pc R Z P)|].
  intros s m (->&d&rest&D&Store&->&Idle). unfold finish_level,bind0.
  eapply resume3;[exact (FourWrite.store_possible _ _ _ _ _ _ _ Store)|].
  apply SRead. rewrite Idle. constructor.
Qed.
Print Assumptions level_run.

Theorem after_level rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101D84" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R0 rs = Ox"0000000000000000" ->
  register_lookup R1 rs = Ox"0000000000107000" ->
  register_lookup R30 rs = option_link ->
  (exists u, increment (level_done rs) u) /\
  forall u, increment (level_done rs) u ->
    (exists last, OptionReturn.option_return u last) /\
    forall last, OptionReturn.option_return u last ->
      project_setup last (set_level ram 0) = QuietSetter.option_return (set_level ram 0).
Proof.
  intros R P E Z B L.
  assert (Enc:register_lookup __ThisInstrEnc (level_done rs) = __A64)
    by (unfold level_done,clear_guard,mark_pair,reset,clear_branch;simplify_regs;exact E).
  split;[eexists;apply move_pc;[exact Enc|reflexivity]|].
  intros u U. apply (move_pc _ _ Enc) in U. subst u.
  assert (Next:pc_after (level_done rs) = pc_next (level_done rs)).
  { unfold pc_after,level_done,clear_guard,mark_pair,reset,clear_branch. simplify_regs. reflexivity. }
  rewrite Next.
  assert (Ready:ready_at (pc_next (level_done rs))).
  { unfold pc_next,level_done,clear_guard,mark_pair,reset,clear_branch. preserve_ready. exact R. }
  assert (K:forall last,OptionReturn.option_return (pc_next (level_done rs)) last <->
    last = option_back (clear_branch (pc_next (level_done rs)))).
  { intro last. apply option_return_iff;[exact (proj1 (proj1 Ready))|..];
    unfold pc_next,level_done,clear_guard,mark_pair,reset,clear_branch;simplify_regs;
    [exact L|rewrite P;reflexivity|exact E]. }
  split;[eexists;apply K;reflexivity|].
  intros last H. apply K in H. subst last.
  unfold project_setup,option_back,pc_next,level_done,clear_guard,mark_pair,reset,clear_branch.
  simplify_regs. rewrite Z,B,L. reflexivity.
Qed.
Print Assumptions after_level.
