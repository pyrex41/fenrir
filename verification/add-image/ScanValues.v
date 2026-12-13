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

Require Import ScanIndex.

Definition image_octet i : mword 8 := stdpp.bitvector.definitions.Z_to_bv 8 (image_ram (Image.message + Z.of_nat i)).
Lemma byte_value i ram : strings ram -> (i <= List.length Application.site)%nat ->
  ram (uint (at_index i)) = uint (image_octet i).
Proof.
  intros (_&Site) L. rewrite (proj1 (index_facts _ L)).
  rewrite Site.
  - assert (All:forallb (fun j => Z.eqb (image_ram (Image.message + Z.of_nat j))
                   (uint (image_octet j))) (seq 0 (S (List.length Application.site))) = true)
      by (vm_compute;reflexivity).
    apply forallb_forall with (x:=i) in All;[now apply Z.eqb_eq|apply in_seq;lia].
  - change (List.length Image.site_bytes) with (S (List.length Application.site)). lia.
Qed.

Lemma index_walk rs d i : ready_at rs -> plain_gpr MemOp_LOAD d ->
  (i <= List.length Application.site)%nat -> walk_for MemOp_LOAD rs (at_index i) d.
Proof.
  intros (_&R&_&W&F) D L.
  destruct (index_facts _ L) as (_&_&A&T&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&Labels&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U Labels)].
Qed.

Theorem index_read rs ram d i :
  ready_at rs -> plain_gpr MemOp_LOAD d -> strings ram ->
  (i <= List.length Application.site)%nat ->
  stage (loaded_octet rs ram (at_index i) d (image_octet i)) rs
    (single_octet (at_index i) d) (cons (Name InGuardedPage) nil).
Proof.
  intros R D S L.
  destruct (ready_clear _ R) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_&Endian&_).
  destruct (valid_fields _ (proj1 R)) as (_&P&_).
  apply read_octet;try assumption.
  - apply aligned_iff;[lia|apply Z.mod_1_r].
  - exact (index_walk rs d i R D L).
  - exact (proj1 (proj2 (index_facts i L))).
  - exact (clean_any_size 1 _ _ D (running_profile _ Route Run) _).
  - exact (byte_value _ _ S L).
Qed.
Print Assumptions byte_value.
Print Assumptions index_walk.
Print Assumptions index_read.
