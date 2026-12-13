(* Read the source pointer saved by the reporter. *)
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

Lemma slot_read_walk rs d (v:mword 64) : ready_at rs -> plain_gpr MemOp_LOAD d ->
  uint v = Image.slot -> walk_for MemOp_LOAD rs v d.
Proof.
  intros (_&R&_&W&F) D E.
  destruct (slot_facts _ E) as (A&T&_&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&L&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U L)].
Qed.

Lemma slot_readable (p:mword 64) : uint p = Image.slot -> readable_identity p.
Proof.
  intro E. destruct (slot_facts _ E) as (_&_&I&_).
  intros a (N&V&P). split.
  - split;[exact N|]. split;[exact V|]. unfold ordinary_ram. now rewrite P.
  - unfold data_ram,ordinary_ram. rewrite P,(site_constant p E). split;vm_compute;reflexivity.
Qed.

Theorem read_saved_location rs ram d (p:mword 64) :
  ready_at rs -> plain_gpr MemOp_LOAD d -> uint p = Image.slot ->
  load 8 ram Image.slot = Image.message ->
  let v := SailJoin.word Image.message in
  reload ram d (clear_guard rs) v rs (single_read p d) (read_trace p v).
Proof.
  intros R D E Bytes v. apply prepared_read;try assumption.
  - rewrite (site_constant _ E). vm_compute. reflexivity.
  - exact (slot_read_walk _ _ _ R D E).
  - exact (slot_readable _ E).
  - rewrite E,Bytes. vm_compute. reflexivity.
Qed.
Print Assumptions slot_read_walk.
Print Assumptions slot_readable.
Print Assumptions read_saved_location.
