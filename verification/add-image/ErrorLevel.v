(* Track the actual log cell through both diagnostic writes. *)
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

Require Import ScanEntry ScanStart.

Require Import ScanPath ScanValues ScanRead ScanIndex.

Require Import ScanInputs ScanStage ScanReceive.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ScanDecode ScanReply.

Require Import ScanFinish ScanRun.

Require Import ScanResult ScanDecision ScanIncrement ScanBranch ScanTotal.
Require Import ScanFetch.

Require Import ScanFields.

Require Import ScanIteration.

Require Import ScanLoop ScanLength ScanTrim ScanTrace.
Require Import ScanComplete SiteConsole.

Require Import SiteDelivery.

Require Import SiteOutput CallerRead CallerBytes RuntimeReturn RuntimeStatus.

Require Import OutputReturn OverflowStatus QuietWrapper.
Require Import ErrorCompletion OutputLevel QuietMemory.
Definition level_output write l ram first rs :=
  second_done write l ram first rs /\
  forall t, trim rs t ->
  forall c, second_console t c ->
  forall req, call_write c req ->
  forall last out n chunk, written write ram req last out n chunk ->
    error_exit out last /\ log_level out = 0.

Definition through_level_exit write l ram rs s m :=
  through_output write l ram rs s m /\
  let t := mark_pair 616 rs in
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
    forall endreg, finish_report z endreg ->
    forall next, error_branch endreg next ->
    forall c, first_console next c ->
    forall req, call_write c req ->
    forall last out n chunk, written write after req last out n chunk ->
      forall r, locate last r ->
      forall z0, sexec r (write_reg __BranchTaken false) z0 tt ->
      stage (fun s0 m0 => source_read out (mark_pair 630 z0) s0 m0 /\ scan_entry l s0 /\
        forall u, increment (source_loaded s0) u ->
        forall start, start_count u start ->
        all_scans regstate (iteration out) (level_output write l out chunk)
          start (Application.site ++ [0])%list)
        (reset z0) (__DecodeA64 (uint (register_lookup _PC r)) (wrapper_word 39))
        (cons (Name SEE) nil).

Require Import ReportStages.
Lemma extend_level_exit x y ram rs write :
  log_level ram = 0 -> let l := sample_layout x y in
  report_stage rs (through_error_exit write l ram rs) ->
  report_stage rs (through_level_exit write l ram rs).
Proof.
  intros Level l H. unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m (D&Exit).
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear.
  pose proof (diagnostic_level x y write ram rs s m D target U) as Preserved.
  pose proof (proj2 (proj1 (proj1 D)) target U z Z endreg End next N c K) as Delivered.
  destruct (proj2 (proj2 Delivered req Run) last out n chunk W) as (_&Mem&_).
  assert (L:log_level out = 0) by (rewrite Mem,Preserved;exact Level).
  eapply refine_stage;[exact (Exit target U z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear)|].
  intros s0 m0 (Read&Begin&All). split;[exact Read|]. split;[exact Begin|].
  intros u Advance start Zero.
  eapply scan_postcondition;[exact (All u Advance start Zero)|].
  intros exit (Done&Return). split;[exact Done|]. intros t2 Trim c2 Call req2 Run2 last2 out2 n2 chunk2 W2.
  split;[exact (Return t2 Trim c2 Call req2 Run2 last2 out2 n2 chunk2 W2)|].
  pose proof (proj1 (proj2 (proj2 Done t2 Trim) c2 Call)) as Second.
  destruct (proj2 (proj2 (proj2 Second req2 Run2)) last2 out2 n2 chunk2 W2) as (_&Same&_).
  now rewrite Same.
Qed.
Print Assumptions extend_level_exit.
