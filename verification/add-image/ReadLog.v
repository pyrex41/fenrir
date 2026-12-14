(* Read the log level from the same memory returned by console delivery. *)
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
Require Import CallerDecode RuntimeReturn OverflowStatus SiteDelivery.
Require Import ReturnStatus.

Require Import QuietScratch.
Require Exit.
Require Import CallerCompletion ExitProjection.
Require Import QuietWrapper QuietMemory OutputLevel ErrorCompletion SuccessExit ReleasePath Segment SegmentBind.
Local Opaque Exit.exit_run.
Definition observe_level (level:Z) rs :=
  option_map (fun t => (Exit.ip t,Exit.r8 t,Exit.r0 t,Exit.depth t,
    List.forallb (fun '(a,n,_) => Exit.area a n) (Exit.spills t)))
    (Exit.exit_run 48 level (exit_projection rs)).

Definition level_return code level s :=
  let loaded := caller_loaded s runtime_link in
  (exists u, increment loaded u) /\ forall u, increment loaded u ->
    (exists last, runtime_return u last) /\ forall last, runtime_return u last ->
      status_is code last /\ observe_level level last =
        Some (0x1029c4,94,uint code,-48,true).

Definition level_exit level code ram rs :=
  fetched rs (wrapper_word 47) /\
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    let initial := mark_pair 628 z in
    let op := __DecodeA64 (uint (register_lookup _PC z)) (wrapper_word 47) in
    stage (fun s m => caller_read ram runtime_link initial s m /\ level_return code level s)
      (reset z) op (cons (Name SEE) nil) /\
    sexec (reset z) op (caller_loaded initial runtime_link) tt.

Definition memory_exit code ram rs := level_exit (log_level ram) code ram rs.

Lemma read_level code ram rs :
  log_level ram = 0 -> quiet_wrapper code ram rs -> memory_exit code ram rs.
Proof.
  intros Level (Fetch&Run&All). unfold memory_exit. rewrite Level.
  split;[exact Fetch|]. split;[exact Run|]. intros z Step.
  destruct (All z Step) as (Path&Exec). split;[|exact Exec].
  eapply refine_stage;[exact Path|]. intros s m (Read&Start&Next).
  split;[exact Read|]. split;[exact Start|]. intros u U.
  destruct (Next u U) as (End&Post). split;[exact End|].
  intros last Return. destruct (Post last Return) as (Status&Obs).
  split;[exact Status|]. unfold observe_level. unfold observe_exit in Obs. exact Obs.
Qed.
Print Assumptions read_level.

Lemma success_memory_exit write z rs ram last out n chunk :
  level_sum write z (rs,ram) -> written write ram rs last out n chunk ->
  progresses regstate release_path (memory_exit (Ox"0000000000000000") out) last.
Proof.
  intros ((_&Return)&Level) W.
  eapply segment_map;[exact (Return last out n chunk W)|].
  intros t Q. exact (read_level _ _ _ (Level last out n chunk W) Q).
Qed.
Print Assumptions success_memory_exit.

Lemma error_memory_exit ram rs :
  error_exit ram rs /\ log_level ram = 0 ->
  (exists t, select_status rs t) /\
  forall t, select_status rs t -> memory_exit (Ox"0000000000000001") ram t.
Proof.
  intros ((Ex&All)&L). split;[exact Ex|].
  intros t T. exact (read_level _ _ _ L (All t T)).
Qed.
Print Assumptions error_memory_exit.
