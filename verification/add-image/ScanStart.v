(* The counter starts at zero immediately after the source pointer load. *)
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
Require Import LocationFinish LocationWord LocateAfterPrefix.

Require Import LocationDecode.

Require Import LocationPath SailCheckMark.

Definition start_count rs last :=
  fragment (ranged mark_writes) (wrapper_word 40) rs last.

Lemma start_count_iff rs last :
  register_lookup _PC rs = Ox"0000000000102A98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (start_count rs last <-> last = pc_next (zeroed rs)).
Proof.
  intros P E. unfold start_count.
  rewrite (fragment_step _ _ _ _ (zeroed rs)).
  - unfold pc_after,zeroed,marked,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. replace (wrapper_word 40) with (at_body 6) by reflexivity.
    exact (proj1 (mark_safe pc (clear_branch rs))).
  - intros pc s. replace (wrapper_word 40) with (at_body 6) by reflexivity.
    apply mark_ok.
  - unfold zeroed,marked,reset,clear_branch. simplify_regs. exact E.
Qed.

Definition count_ready l rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = frame l /\
  register_lookup R0 rs = source_pointer /\ uint (register_lookup R1 rs) = 0 /\
  register_lookup _PC rs = Ox"0000000000102A9C" /\ fetched rs (wrapper_word 41).

Theorem begin_count l rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = frame l -> register_lookup R0 rs = source_pointer ->
  register_lookup _PC rs = Ox"0000000000102A98" ->
  (exists last, start_count rs last) /\
  forall last, start_count rs last -> count_ready l last.
Proof.
  intros R E S B P. split;[eexists;apply (start_count_iff _ _ P E);reflexivity|].
  intros last H. apply (start_count_iff _ _ P E) in H. subst last.
  unfold count_ready,pc_next,zeroed,marked,reset,clear_branch. split.
  - preserve_ready. exact R.
  - unfold sp,fetched. simplify_regs. rewrite P.
    split;[exact E|]. split;[exact S|]. split;[exact B|]. vm_compute. now repeat split.
Qed.
Print Assumptions start_count_iff.
Print Assumptions begin_count.
