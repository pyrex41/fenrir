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

(* Observe the actual register at word 43, before the branch. *)
Definition iteration ram rs x again last :=
  exists t u, fetch_byte ram rs t /\ bump t u /\
    x = uint (register_lookup R2 u) /\
    again = test_byte (register_lookup R2 u) /\ decide_again again u last.

Lemma iteration_exact l ram i rs :
  loop_head l i rs -> scan_inputs ram -> (i <= List.length Application.site)%nat ->
  let u := counted (after_byte rs i) in
  let v := uint (image_octet i) in let go := negb (Z.eqb v 0) in
  forall x again last, iteration ram rs x again last <->
    x = v /\ again = go /\ last = branched go u.
Proof.
  intros Head In L u v go.
  destruct (after_byte_fields _ _ _ Head) as (T&Byte).
  destruct (counted_fields _ _ _ T L) as (C&Keep).
  assert (Read:register_lookup R2 u = widened (image_octet i)) by (rewrite <- Byte;exact Keep).
  assert (Test:test_byte (register_lookup R2 u) = go).
  { rewrite Read,test_byte_correct,widened_value;[reflexivity|].
    rewrite widened_value,octet_unsigned. exact (bv_unsigned_in_range 8 (image_octet i)). }
  destruct T as (_&Et&_&_&_&Pt).
  destruct C as (Ready&Eu&_&_&_&Pu). pose proof (proj1 (proj1 (proj1 Ready))) as User.
  intros x again last. split.
  - intros (t&w&F&B&X&A&D).
    apply (fetch_byte_iff l ram rs i t Head In L) in F. subst t.
    apply (bump_iff _ _ Pt Et) in B. change (w = u) in B. subst w.
    rewrite Test in A. subst again. rewrite Read,widened_value in X.
    split;[exact X|]. split;[reflexivity|]. apply (decide_iff _ _ _ User Pu Eu Test). exact D.
  - intros (->&->&->). exists (after_byte rs i),u.
    split;[apply (fetch_byte_iff l ram rs i _ Head In L);reflexivity|].
    split;[apply (bump_iff _ _ Pt Et);reflexivity|].
    split;[rewrite Read,widened_value;reflexivity|].
    split;[symmetry;exact Test|]. apply (decide_iff _ _ _ User Pu Eu Test). reflexivity.
Qed.
Print Assumptions iteration_exact.
