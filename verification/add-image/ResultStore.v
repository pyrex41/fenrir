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
Definition result_base := uint caller_slot - 64.
Lemma result_window i : (i < 64)%nat -> window_checks result_base i = true.
Proof.
  intro Bound.
  assert (All:forallb (window_checks result_base) (seq 0 64) = true)
    by (vm_compute;reflexivity).
  apply forallb_forall with (x:=i) in All;[exact All|]. apply in_seq. lia.
Qed.

Theorem result_store rs ram p d v i :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  (i < 64)%nat -> uint (p:mword 64) = result_base + Z.of_nat i ->
  stage (stored_byte rs ram p d v) rs (Mem_set p 1 d v)
    (cons (Name InGuardedPage) nil).
Proof.
  intros Ready D L Addr.
  destruct (window_facts _ _ (result_window i L)) as (Val&Identity&A&T&S).
  assert (Eq:p = offset_word result_base i).
  { apply bv_eq. rewrite <- !word_unsigned. now rewrite Addr,Val. }
  subst p.
  destruct (ready_clear _ Ready) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_).
  destruct (valid_fields _ (proj1 Ready)) as (_&P&_&(_&Feature)&Endian&_).
  assert (Align:IsAligned__1 (offset_word result_base i) 1 = true)
    by (apply aligned_iff;[lia|apply Z.mod_1_r]).
  eapply stage_after_reads;[apply store_dispatch;[exact (proj1 (proj1 (proj1 D)))|exact Align|exact Feature|exact Endian]|].
  apply write_octet;try assumption.
  - destruct Ready as (_&R&_&W&Impl).
    split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
    destruct R as (U&Labels&Tr&_).
    assert (N:no_d128 rs) by (unfold no_d128; rewrite Impl; exact core_d128).
    eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr Impl U Labels)].
  - exact (clean_any_size 1 _ _ D (running_profile _ Route Run) _).
Qed.
Print Assumptions result_window.
Print Assumptions result_store.

Require Import OutputFrame OutputDigit.
Theorem result_digit initial ram rs u j d :
  ready_at rs -> plain_gpr MemOp_STORE d -> uint (sp rs) = result_base ->
  (j < 64)%nat -> uint (register_lookup R2 rs) = Z.of_nat (64-S j) ->
  uint (register_lookup R3 rs) = output_digit u j ->
  written_suffix initial ram result_base 64 u j ->
  let p := add_vec (sp rs) (register_lookup R2 rs) in
  let b := output_octet (register_lookup R3 rs) in
  stage (fun s m => s = clear_guard rs /\ exists out,
    ByteReply.stores_byte ram out p d b m /\ written_suffix initial out result_base 64 u (S j))
    rs (Mem_set p 1 d b) (cons (Name InGuardedPage) nil).
Proof.
  intros R D Base L Index Digit Frame p b.
  assert (Bound:result_base + 64 <= 2^64) by (vm_compute;congruence).
  assert (Addr:uint p = result_base + Z.of_nat (64-S j)).
  { unfold p. rewrite output_address by lia. now rewrite Index,Base. }
  eapply refine_stage;[exact (result_store rs ram p d b (64-S j) R D ltac:(lia) Addr)|].
  intros s m (->&Store). split;[reflexivity|]. eexists. split;[exact Store|].
  rewrite <- Base in Frame |- *. apply output_update;try assumption;lia.
Qed.
Print Assumptions result_digit.
