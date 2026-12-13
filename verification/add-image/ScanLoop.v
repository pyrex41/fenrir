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

Theorem compiled_iteration l ram :
  scan_inputs ram ->
  iteration_correct regstate (iteration ram) (loop_exit l) (loop_head l) ram
    Image.message (List.length Application.site).
Proof.
  intros In i rs L Head.
  pose proof (iteration_exact l ram i rs Head In L) as Exact.
  split.
  - eexists _,_,_. apply Exact. repeat split;reflexivity.
  - intros x again last Run. apply Exact in Run.
    destruct Run as (->&->&->).
    pose proof (byte_value i ram (proj1 In) L) as Value.
    rewrite (proj1 (index_facts _ L)) in Value.
    split;[symmetry;exact Value|].
    pose proof (proj1 (after_byte_fields _ _ _ Head)) as T.
    pose proof (proj1 (counted_fields _ _ _ T L)) as C.
    destruct (Z.eqb (uint (image_octet i)) 0) eqn:Test; split;try reflexivity.
    + apply Z.eqb_eq in Test. pose proof (terminal_index i L Test) as E.
      subst i. exact (branch_fields _ _ _ false C).
    + exact (branch_fields _ _ _ true C).
Qed.

Theorem compiled_scan l ram rs :
  scan_inputs ram -> count_ready l rs ->
  all_scans regstate (iteration ram) (loop_exit l) rs (Application.site ++ [0])%list.
Proof.
  intros In (R&E&S&B&I&P&_).
  eapply diagnostic_scan;[exact (proj1 In)|exact (compiled_iteration l ram In)|].
  split;[exact R|]. split;[exact E|]. split;[exact S|].
  split;[exact B|]. split;[exact I|exact P].
Qed.
Print Assumptions compiled_iteration.
Print Assumptions compiled_scan.
