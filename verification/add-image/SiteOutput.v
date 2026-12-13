(* Compose both diagnostic chunks along the same overflow execution. *)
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

Definition second_done write l ram first rs :=
  scan_finished l rs /\
  forall t, trim rs t ->
    (exists c, second_console t c) /\
    forall c, second_console t c ->
      delivered_site write l ram c /\
      forall req, call_write c req ->
      forall last out n chunk, written write ram req last out n chunk ->
        (first :: chunk :: nil)%list = (Loaded.prefix :: Application.site :: nil)%list.

Lemma finish_output write l ram first rs :
  scan_inputs ram -> full_write write -> first = Loaded.prefix ->
  counted_scan l ram rs ->
  all_scans regstate (iteration ram) (second_done write l ram first)
    rs (Application.site ++ [0])%list.
Proof.
  intros In Full -> Scan. eapply scan_postcondition;[exact Scan|].
  intros exit Done. split;[exact Done|]. intros t Trim.
  destruct (site_arguments _ _ (proj2 (proj2 Done) t Trim)) as (Exists&All).
  split;[exact Exists|]. intros c Call.
  pose proof (site_delivery l ram write c (proj1 In) Full (All c Call)) as D.
  split;[exact D|]. intros req Run last out n chunk W.
  destruct (proj2 (proj2 (proj2 D req Run)) last out n chunk W) as (_&_&_&->&_).
  reflexivity.
Qed.
Print Assumptions finish_output.

Definition through_output write l ram rs s m :=
  through_scan_entry write l ram rs s m /\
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
        all_scans regstate (iteration out) (second_done write l out chunk)
          start (Application.site ++ [0])%list)
        (reset z0) (__DecodeA64 (uint (register_lookup _PC r)) (wrapper_word 39))
        (cons (Name SEE) nil).

Theorem sample_output_chunks x y ram write :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram -> full_write write ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_output write l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial Full l path.
  destruct (sample_scan_entry x y ram write X Y O Initial Full) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear.
  destruct (proj2 D target U z Z endreg End next N c K req Run last out n chunk W) as (Inputs&_&Enter).
  pose proof (proj2 (proj1 D) target U z Z endreg End next N c K) as Delivered.
  destruct (proj2 (proj2 Delivered req Run) last out n chunk W) as (_&_&_&First&_).
  eapply refine_stage;[exact (scan_from_entry _ _ _ Inputs (Enter r Locate) _ Clear)|].
  intros s0 m0 (Read&Begin&All). split;[exact Read|]. split;[exact Begin|].
  intros u Advance start Zero.
  exact (finish_output write l out chunk start Inputs Full First (All u Advance start Zero)).
Qed.
Print Assumptions sample_output_chunks.
