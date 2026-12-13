(* Address facts for every character, including the terminator. *)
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

Definition at_index i := SailJoin.word (Image.message + Z.of_nat i).
Definition address_checks i :=
  let p := at_index i in
  let pa := subrange_vec_dec p 55 0 in
  let hi := subrange_vec_dec pa (Z.sub (length_mword pa) 1) 16 in
  (Z.eqb (uint p) (Image.message + Z.of_nat i) &&
   Z.eqb (uint pa) (uint p) &&
   negb (eq_vec hi (ZeroExtend1 (Z.add (Z.sub (Z.sub 56 1) 16) 1) UART_BASE)) &&
   negb (eq_vec hi (ZeroExtend1 (Z.add (Z.sub (Z.sub 56 1) 16) 1) GIC_BASE)) &&
   eq_vec ((vec_of_bits [access_vec_dec p 55]) : mword 1) ('b"0") &&
   eq_vec (update_subrange_vec_dec p 59 56
     (replicate_bits ((vec_of_bits [access_vec_dec p 55]) : mword 1) 4)) p &&
   eq_vec (update_subrange_vec_dec p 59 56 (Ox"0" : mword 4)) p &&
   is_zero_subrange p 63 56 && is_zero_subrange p 55 56)%bool.

Lemma checked_indices i : (i <= List.length Application.site)%nat -> address_checks i = true.
Proof.
  intro Bound.
  assert (All:forallb address_checks (seq 0 (S (List.length Application.site))) = true)
    by (vm_compute;reflexivity).
  apply forallb_forall with (x:=i) in All;[exact All|]. apply in_seq. lia.
Qed.

Theorem index_facts i : (i <= List.length Application.site)%nat ->
  let p := at_index i in
  uint p = Image.message + Z.of_nat i /\ octet_identity p /\
  AArch64_GetVARange p = VARange_LOWER /\ stable_tag p /\
  forall b k t, is_zero_subrange p (AArch64_AddrTop b k t) 56 = true.
Proof.
  intros L p. pose proof (checked_indices i L) as H. unfold address_checks in H.
  repeat rewrite Bool.andb_true_iff in H.
  destruct H as ((((((((U&V)&A)&B)&Low)&Tag)&Zero)&Top)&Bot).
  apply Z.eqb_eq in U. apply Z.eqb_eq in V.
  apply Bool.negb_true_iff in A. apply Bool.negb_true_iff in B.
  split;[exact U|]. split.
  - intros a (_&Addr&Phys). split;[exact Addr|]. unfold data_ram,ordinary_ram.
    rewrite Phys. split;[now split|exact V].
  - split;[unfold AArch64_GetVARange,p;rewrite Low;reflexivity|].
    split;[split;apply eq_vec_true_iff;assumption|].
    intros b k t. unfold AArch64_AddrTop.
    repeat match goal with |- context [if ?c then _ else _] => destruct c end;assumption.
Qed.
Print Assumptions checked_indices.
Print Assumptions index_facts.
