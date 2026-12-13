(* Wrapper return proof. CallerBytes handles the saved link at the wrapper stack pointer. *)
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
Require Import CallerStage CallerRead.
Require Import SiteOutput.
Lemma load_preserved_range n (m out:memory) p :
  (forall q, p <= q < p + Z.of_nat n -> out q = m q) ->
  load n out p = load n m p.
Proof.
  revert p. induction n; intros p H; [reflexivity|].
  cbn [load]. rewrite H by lia. rewrite IHn;[reflexivity|].
  intros q Q. apply H. lia.
Qed.

Lemma caller_preserved x y (m out:memory) :
  let l := sample_layout x y in
  (forall q, (q < spill l \/ spill l + 16 <= q) ->
    (q < Image.slot \/ Image.slot + 8 <= q) -> out q = m q) ->
  load 8 out (uint caller_slot) = load 8 m (uint caller_slot).
Proof.
  intros l H. apply load_preserved_range. intros q Q.
  change (0x13fff0 <= q < 0x13fff0 + Z.of_nat 8) in Q.
  apply H;right;[change (0x13ffe0 + 16 <= q)|unfold Image.slot];lia.
Qed.

Theorem after_output_saved x y write ram rs s m :
  through_output write (sample_layout x y) ram rs s m ->
  let t := mark_pair 616 rs in
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    load 8 after (uint caller_slot) = load 8 ram (uint caller_slot).
Proof.
  intros ((C&_)&_) t target U after.
  destruct C as (C&_).
  destruct (proj2 (proj1 (proj1 (proj1 (proj1 (proj1 C))))) target U) as (_&_&_&_&Other&_).
  exact (caller_preserved x y ram after Other).
Qed.
Print Assumptions load_preserved_range.
Print Assumptions caller_preserved.
Print Assumptions after_output_saved.
