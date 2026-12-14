(* Read any octet with checked window facts and a matching RAM value. *)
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
Require Import ArgumentBytes.
Lemma window_walk rs d base i : ready_at rs -> plain_gpr MemOp_LOAD d ->
  window_checks base i = true -> walk_for MemOp_LOAD rs (offset_word base i) d.
Proof.
  intros (_&R&_&W&F) D L.
  destruct (window_facts _ _ L) as (_&_&A&T&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&Labels&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U Labels)].
Qed.

Theorem window_octet rs (ram:memory) d base i (v:mword 8) :
  ready_at rs -> plain_gpr MemOp_LOAD d -> window_checks base i = true ->
  ram (base + Z.of_nat i) = uint v ->
  stage (loaded_octet rs ram (offset_word base i) d v) rs
    (single_octet (offset_word base i) d) (cons (Name InGuardedPage) nil).
Proof.
  intros R D L B.
  destruct (ready_clear _ R) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_&Endian&_).
  destruct (valid_fields _ (proj1 R)) as (_&P&_).
  apply read_octet;try assumption.
  - apply aligned_iff;[lia|apply Z.mod_1_r].
  - exact (window_walk rs d base i R D L).
  - exact (proj1 (proj2 (window_facts _ _ L))).
  - exact (clean_any_size 1 _ _ D (running_profile _ Route Run) _).
  - rewrite (proj1 (window_facts _ _ L)). exact B.
Qed.
Definition separator_address := offset_word arg_base 13.
Lemma separator_octet x y rs ram d :
  ready_at rs -> plain_gpr MemOp_LOAD d -> arg_bytes x y ram ->
  stage (loaded_octet rs ram separator_address d (Ox"20")) rs
    (single_octet separator_address d) (cons (Name InGuardedPage) nil).
Proof.
  intros R D B. apply window_octet;[exact R|exact D|vm_compute;reflexivity|].
  exact (separator_byte x y ram B).
Qed.
Print Assumptions window_walk.
Print Assumptions window_octet.
Print Assumptions separator_octet.
