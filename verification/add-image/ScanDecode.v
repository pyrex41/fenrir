(* Supply the scan invariant with the bytes preserved across delivery. *)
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

Lemma indexed_exact rs i :
  register_lookup R0 rs = source_pointer ->
  uint (register_lookup R1 rs) = Z.of_nat i ->
  indexed_address rs = at_index i.
Proof.
  intros B I. unfold indexed_address. rewrite B.
  change (bv_add source_pointer (register_lookup R1 rs) = at_index i).
  apply bv_eq. rewrite word_unsigned in I. rewrite bv_add_unsigned,I.
  unfold at_index,SailJoin.word. rewrite Z_to_bv_unsigned. reflexivity.
Qed.

Definition at_byte i ram initial s m :=
  s = initial /\ ready_at s /\ exists d, plain_gpr MemOp_LOAD d /\
    m = read_indexed (at_index i) d /\
    stage (loaded_octet s ram (at_index i) d (image_octet i)) s
      (single_octet (at_index i) d) (cons (Name InGuardedPage) nil).

Theorem decode_byte rs ram pc i :
  ready_at rs -> register_lookup R0 rs = source_pointer ->
  uint (register_lookup R1 rs) = Z.of_nat i ->
  (i <= List.length Application.site)%nat -> scan_inputs ram ->
  stage (at_byte i ram (mark_pair 656 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 41)) (cons (Name SEE) nil).
Proof.
  intros R B I L (_&All). rewrite indexed_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 656 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (Addr:indexed_address t = at_index i).
  { apply indexed_exact;unfold t,mark_pair,reset;simplify_regs;assumption. }
  destruct (proj1 Ready) as (D&S&Labels&_).
  eapply refine_stage;[apply serve_octet|].
  - exact (proj1 D).
  - exact Labels.
  - intros d Kind. apply octet_dispatch;[exact Kind|apply aligned_iff;[lia|apply Z.mod_1_r]|].
    exact (proj2 (proj1 (access_ready _ D S))).
  - intros s m (->&d&Kind&->). split;[reflexivity|]. split;[exact Ready|].
    exists d. split;[exact Kind|]. split;[rewrite <- Addr;reflexivity|exact (All _ _ _ Ready Kind L)].
Qed.
Print Assumptions indexed_exact.
Print Assumptions decode_byte.
