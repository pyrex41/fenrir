(* Carry all allowed replies through the compiled byte register update. *)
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
Definition length_ready l rs :=
  positioned l (List.length Application.site) (Ox"0000000000102AAC") rs /\
  fetched rs (wrapper_word 45).

Definition scan_finished l rs :=
  loop_exit l rs /\ (exists t, trim rs t) /\ forall t, trim rs t -> length_ready l t.

Definition counted_scan l ram rs :=
  all_scans regstate (iteration ram) (scan_finished l) rs (Application.site ++ [0])%list.

Theorem scan_to_call l ram rs :
  scan_inputs ram -> count_ready l rs -> counted_scan l ram rs.
Proof.
  intros In Ready. eapply scan_postcondition;[exact (compiled_scan l ram rs In Ready)|].
  intros t Exit. split;[exact Exit|]. exact (trim_exact l t Exit).
Qed.

Theorem scan_observation l ram rs :
  counted_scan l ram rs ->
  (exists t, run_scan regstate (iteration ram) rs (Application.site ++ [0])%list t) /\
  forall trace t, run_scan regstate (iteration ram) rs trace t ->
    trace = (Application.site ++ [0])%list /\ scan_finished l t.
Proof.
  intro All. split.
  - destruct (scan_exists _ _ _ _ _ All) as (t&Run&_). now exists t.
  - intros trace t Run. exact (scan_unique_trace _ _ _ _ _ _ Run _ All).
Qed.

Theorem scan_from_entry l ram rs :
  scan_inputs ram -> enter_scan l ram rs ->
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    stage (fun s m => source_read ram (mark_pair 630 z) s m /\ scan_entry l s /\
      forall u, increment (source_loaded s) u ->
      forall last, start_count u last -> counted_scan l ram last)
      (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 39))
      (cons (Name SEE) nil).
Proof.
  intros In (_&_&All) z Start. eapply refine_stage;[exact (All z Start)|].
  intros s m (Read&Begin). split;[exact Read|]. split;[exact Begin|].
  intros u Advance last Zero.
  exact (scan_to_call _ _ _ In (proj2 (proj2 Begin u Advance) last Zero)).
Qed.
Print Assumptions scan_to_call.
Print Assumptions scan_observation.
Print Assumptions scan_from_entry.
