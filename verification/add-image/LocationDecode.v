(* Check the pointer load against the wrapper decoder. *)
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

Lemma source_transfer pc :
  __DecodeA64 pc (wrapper_word 39) = SEE_guard 630 get_site.
Proof. rewrite load_location. reflexivity. Qed.

Definition source_read ram initial s m :=
  source_result initial s m /\ forall d, plain_gpr MemOp_LOAD d ->
    m = read_source (source_address s) d ->
    reload ram d (source_loaded s) tt s m (source_trace s).

Lemma decode_source rs pc ram :
  ready_at rs -> uint (register_lookup R0 rs) + 88 = Image.slot ->
  load 8 ram Image.slot = Image.message ->
  stage (source_read ram (mark_pair 630 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 39)) (cons (Name SEE) nil).
Proof.
  intros R Base Bytes. rewrite source_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 630 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (P:uint (source_address t) = Image.slot).
  { assert (B:register_lookup R0 rs = Ox"0000000000108000").
    { apply stdpp.bitvector.definitions.bv_eq. rewrite word_unsigned in Base.
      unfold Image.slot in Base. change (stdpp.bitvector.definitions.bv_unsigned (register_lookup R0 rs) = 1081344). lia. }
    unfold source_address,t,mark_pair,reset. simplify_regs. rewrite B. vm_compute. reflexivity. }
  destruct (proj1 Ready) as (D&S&L&_).
  eapply refine_stage;[apply serve_source;[exact (proj1 D)|exact L|]|].
  - apply can_load;[exact (access_ready _ D S)|]. change (IsAligned__1 (source_address t) 8 = true). rewrite (site_constant _ P). vm_compute. reflexivity.
  - intros s m H. split;[exact H|]. intros d A Eq. rewrite Eq.
    destruct H as (->&_). exact (finish_source _ _ _ Ready A P Bytes).
Qed.
Print Assumptions source_transfer.
Print Assumptions decode_source.
