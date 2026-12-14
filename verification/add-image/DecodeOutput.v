(* One byte at the current command cursor. *)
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

Require Import LocationRead.
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import FormatIssue ByteReply OutputRun ScanReply ByteWrite ResultStore.

Require Import StoreReturn FormatByte.
Definition store_pointer rs := add_vec (sp rs) (register_lookup R2 rs).
Definition store_value rs := output_octet (register_lookup R3 rs).
Definition stored_ram ram rs :=
  replace_byte ram (uint (store_pointer rs)) (uint (store_value rs)).

Lemma decode_output rs ram pc i :
  ready_at rs -> IsAligned__1 (sp rs) 16 = true ->
  (i < 64)%nat -> uint (store_pointer rs) = result_base + Z.of_nat i ->
  stage (emitted (mark_pair 663 rs) ram (store_pointer rs) (store_value rs))
    (reset rs) (__DecodeA64 pc (wrapper_word 26))
    (cons (Name SEE) (cons (Name InGuardedPage) nil)).
Proof.
  intros Ready Align L A.
  eapply stage_then with (before:=cons (Name SEE) nil) (after:=cons (Name InGuardedPage) nil);
    [exact (issue_character rs pc Ready Align)|].
  intros t m (->&d&Kind&->).
  assert (R:ready_at (mark_pair 663 rs))
    by (unfold mark_pair,reset;preserve_ready;exact Ready).
  unfold store_pointer,store_value,sp,mark_pair,reset ;simplify_regs.
  apply finish_store;[exact R|]. exact (result_store _ ram _ d _ i R Kind L A).
Qed.

Theorem output_exact rs ram pc i out last :
  ready_at rs -> IsAligned__1 (sp rs) 16 = true ->
  (i < 64)%nat -> uint (store_pointer rs) = result_base + Z.of_nat i ->
  (output_run ram (reset rs) (__DecodeA64 pc (wrapper_word 26)) out last tt <->
   last = clear_guard (mark_pair 663 rs) /\ out = stored_ram ram rs).
Proof.
  intros R Align L A. pose proof (decode_output rs ram pc i R Align L A) as Dec.
  split.
  - intro H. destruct (output_only _ _ _ _ _ _ _ _ _ Dec H) as (t&m&(->&K)&Run).
    now apply K.
  - intro H. eapply output_stage;[exact Dec|]. intros t m (->&K). apply K. exact H.
Qed.
Print Assumptions decode_output.
Print Assumptions output_exact.
