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

Definition counted rs := pc_next (bumped (clear_branch rs)).
Lemma counted_fields l i rs :
  positioned l i (Ox"0000000000102AA0") rs ->
  (i <= List.length Application.site)%nat ->
  positioned l (S i) (Ox"0000000000102AA4") (counted rs) /\
  register_lookup R2 (counted rs) = register_lookup R2 rs.
Proof.
  intros (R&E&S&B&I&P) L. unfold counted. split.
  - split;[unfold pc_next,bumped,clear_branch,reset;preserve_ready;exact R|].
    assert (Bound:Z.of_nat i + 1 < 2^64).
    { change (i <= 46)%nat in L. lia. }
    pose proof (bump_count rs i I Bound) as N.
    split;[|split;[|split;[|split;[exact N|]]]];
      unfold sp,pc_next,bumped,clear_branch,reset; simplify_regs;try assumption.
    + rewrite P. reflexivity.
  - unfold pc_next,bumped,clear_branch,reset. simplify_regs. reflexivity.
Qed.

Definition branched again rs := pc_after (branch_result again (clear_branch rs)).
Lemma branch_fields l i rs (again:bool) :
  positioned l i (Ox"0000000000102AA4") rs ->
  positioned l i (if again then Ox"0000000000102A9C" else Ox"0000000000102AA8")
    (branched again rs).
Proof.
  intros (R&E&S&B&I&P). destruct again;
    unfold positioned,branched,pc_after,branch_result,clear_branch,reset;
    simplify_regs; split.
  all: try (unfold pc_next; preserve_ready; exact R).
  all: try (preserve_ready; exact R).
  all: unfold sp; try unfold pc_next; simplify_regs; try rewrite P;
    repeat first [assumption|split|reflexivity].
Qed.

Lemma terminal_index i : (i <= List.length Application.site)%nat ->
  uint (image_octet i) = 0 -> i = List.length Application.site.
Proof.
  intros L Zero.
  assert (All:List.forallb (fun j => Bool.eqb (Z.eqb (uint (image_octet j)) 0)
    (Nat.eqb j (List.length Application.site)))
    (List.seq 0 (S (List.length Application.site))) = true) by (vm_compute;reflexivity).
  apply List.forallb_forall with (x:=i) in All;[|apply List.in_seq;lia].
  rewrite Zero in All. apply Nat.eqb_eq.
  destruct (Nat.eqb i (List.length Application.site));[reflexivity|discriminate All].
Qed.
Print Assumptions counted_fields.
Print Assumptions branch_fields.
Print Assumptions terminal_index.
