(* Every output byte in the 64-byte buffer below the saved caller link. *)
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

Require Import ScanReply ScanRead ScanTranslate.
Require Import Coq.Lists.List.

Require Import ScanIndex.

Require Import DigitWindow EntryBuffer Request.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ByteWrite ByteDispatch FormatByte CallerRead Coq.Lists.List.
Require Import FourWrite QuietMemory.
Definition cell_address := offset_word log_cell 0.
Lemma cell_window : window_checks log_cell 0 = true.
Proof. vm_compute. reflexivity. Qed.
Print Assumptions cell_window.

Theorem level_store rs ram d :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  stage (fun s m => s = clear_guard rs /\
    stores_four ram (set_level ram 0) cell_address d (Ox"00000000") m)
    rs (Mem_set cell_address 4 d (Ox"00000000")) (cons (Name InGuardedPage) nil).
Proof.
  intros Ready D.
  destruct (window_facts _ _ cell_window) as (Val&Identity&A&T&S).
  destruct (ready_clear _ Ready) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_).
  destruct (valid_fields _ (proj1 Ready)) as (_&P&_&(_&Feature)&Endian&_).
  assert (Align:IsAligned__1 cell_address 4 = true) by (vm_compute;reflexivity).
  eapply stage_after_reads;[apply FourWrite.store_dispatch;[exact (proj1 (proj1 (proj1 D)))|exact Align|exact Feature|exact Endian]|].
  change (stage (stored_four rs ram cell_address d (Ox"00000000"))
    rs (store_four cell_address d (Ox"00000000")) (cons (Name InGuardedPage) nil)).
  apply write_four;try assumption.
  - destruct Ready as (_&R&_&W&Impl).
    split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
    destruct R as (U&Labels&Tr&_).
    assert (N:no_d128 rs) by (unfold no_d128; rewrite Impl; exact core_d128).
    eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr Impl U Labels)].
  - exact (clean_any_size 4 _ _ D (running_profile _ Route Run) _).
Qed.
Print Assumptions level_store.
