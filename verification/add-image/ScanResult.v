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

Lemma reply_result rs ram p d v t m last :
  byte_post rs ram p d v t m ->
  (byte_run ram t m last tt <-> last = byte_final rs v).
Proof.
  intros (_&a&G&H). destruct H as [r k R P V K T Tag Bytes All]. split.
  - intro Run. apply byte_invert in Run.
    destruct Run as (w&b&W&Rest). rewrite P in W.
    destruct (stage_only _ _ _ _ _ _ _ _ (All w b ltac:(rewrite octet_unsigned;exact W)) Rest)
      as (u&z&(->&->)&End).
    apply byte_invert in End. exact (proj1 End).
  - intros ->. eapply BRead with (v:=v) (b:=None);[now rewrite P|].
    eapply stage_result;[exact (All v None Bytes)|].
    intros u z (->&->). constructor.
Qed.

Lemma byte_result rs ram pc i last :
  ready_at rs -> register_lookup R0 rs = source_pointer ->
  uint (register_lookup R1 rs) = Z.of_nat i ->
  (i <= List.length Application.site)%nat -> scan_inputs ram ->
  (byte_run ram (reset rs) (__DecodeA64 pc (wrapper_word 41)) last tt <->
   last = byte_final (mark_pair 656 rs) (image_octet i)).
Proof.
  intros R B I L In. pose proof (decode_byte rs ram pc i R B I L In) as Dec.
  split.
  - intro Run. destruct (stage_only _ _ _ _ _ _ _ _ Dec Run) as (s&m&(->&Ready&d&G&->&Read)&K).
    destruct (stage_only _ _ _ _ _ _ _ _ (finish_indexed _ _ _ _ _ Ready Read) K)
      as (t&z&H&End). now apply (reply_result _ _ _ _ _ _ _ _ H).
  - intros ->. eapply stage_result;[exact Dec|].
    intros s m (->&Ready&d&G&->&Read).
    eapply stage_result;[exact (finish_indexed _ _ _ _ _ Ready Read)|].
    intros t z H. apply (reply_result _ _ _ _ _ _ _ _ H). reflexivity.
Qed.

Lemma widened_value (v:mword 8) : uint (widened v) = uint v.
Proof.
  rewrite word_unsigned,octet_unsigned.
  change (bv_unsigned (bv_zero_extend 64 (bv_zero_extend 32 v)) = bv_unsigned v).
  rewrite !bv_zero_extend_unsigned by (vm_compute;discriminate). reflexivity.
Qed.
Print Assumptions reply_result.
Print Assumptions byte_result.
Print Assumptions widened_value.
