(* Carry the second diagnostic write through status one in the quiet model. *)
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
Definition error_exit ram rs :=
  (exists t, select_status rs t) /\
  forall t, select_status rs t -> quiet_wrapper (Ox"0000000000000001") ram t.
Theorem error_completion x y write ram c :
  delivered_site write (sample_layout x y) ram c ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  forall req, call_write c req ->
  forall last out n chunk, written write ram req last out n chunk ->
    error_exit out last.
Proof.
  intros D Bytes req Run last out n chunk W.
  destruct (proj2 (proj2 (proj2 D req Run)) last out n chunk W) as (Back&->&_&_&Stack&_).
  destruct (select_status_exact _ _ Back) as (Exists&All).
  split;[exact Exists|]. intros t Step.
  destruct (All t Step) as (R&E&Status&S&P&F).
  assert (SP:sp t = caller_slot) by (rewrite S,<- (proj2 (proj2 (proj2 (proj2 Back)))),Stack;reflexivity).
  apply quiet_wrapper_ready;try assumption. right. reflexivity.
Qed.
Print Assumptions error_completion.
Definition quiet_output write l ram first rs :=
  second_done write l ram first rs /\
  forall t, trim rs t ->
  forall c, second_console t c ->
  forall req, call_write c req ->
  forall last out n chunk, written write ram req last out n chunk ->
    error_exit out last.

Definition through_error_exit write l ram rs s m :=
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
        all_scans regstate (iteration out) (quiet_output write l out chunk)
          start (Application.site ++ [0])%list)
        (reset z0) (__DecodeA64 (uint (register_lookup _PC r)) (wrapper_word 39))
        (cons (Name SEE) nil).

Require Import ReportStages.
Lemma extend_error_exit x y ram rs write :
  load 8 ram (uint caller_slot) = uint runtime_link -> let l := sample_layout x y in
  report_stage rs (through_output write l ram rs) ->
  report_stage rs (through_error_exit write l ram rs).
Proof.
  intros Saved l H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear.
  pose proof (after_output_saved x y write ram rs s m D target U) as Preserved.
  pose proof (proj2 (proj1 (proj1 D)) target U z Z endreg End next N c K) as Delivered.
  destruct (proj2 (proj2 Delivered req Run) last out n chunk W) as (_&Mem&_).
  assert (Link:load 8 out (uint caller_slot) = uint runtime_link)
    by (rewrite Mem,Preserved;exact Saved).
  eapply refine_stage;[exact (proj2 D target U z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear)|].
  intros s0 m0 (Read&Begin&All). split;[exact Read|]. split;[exact Begin|].
  intros u Advance start Zero.
  eapply scan_postcondition;[exact (All u Advance start Zero)|].
  intros exit Done. split;[exact Done|]. intros t2 Trim c2 Call.
  exact (error_completion x y write out c2 (proj1 (proj2 (proj2 Done t2 Trim) c2 Call)) Link).
Qed.
Print Assumptions extend_error_exit.
