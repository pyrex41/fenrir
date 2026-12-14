(* Wrapper return proof. InputRead handles the argument pointer in the information block. *)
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

Definition info_slot : mword 64 := Ox"0000000000108000".
Lemma info_facts :
  AArch64_GetVARange info_slot = VARange_LOWER /\ stable_tag info_slot /\ identity_ok info_slot /\
  forall b k t, is_zero_subrange info_slot (AArch64_AddrTop b k t) 56 = true.
Proof.
  unfold info_slot.
  split;[vm_compute;reflexivity|]. split;[split;vm_compute;reflexivity|].
  split.
  - unfold identity_ok. split; try apply covers_self; vm_compute;
      first [reflexivity|discriminate].
  - intros b k t. unfold AArch64_AddrTop.
    repeat match goal with |- context [if ?c then _ else _] => destruct c end;
      vm_compute;reflexivity.
Qed.

Lemma info_read_walk rs d (v:mword 64) : ready_at rs -> plain_gpr MemOp_LOAD d ->
  v = info_slot -> walk_for MemOp_LOAD rs v d.
Proof.
  intros (_&R&_&W&F) D E.
  subst. destruct info_facts as (A&T&_&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&L&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U L)].
Qed.

Lemma info_readable (p:mword 64) : p = info_slot -> readable_identity p.
Proof.
  intro E. subst. destruct info_facts as (_&_&I&_).
  intros a (N&V&P). split.
  - split;[exact N|]. split;[exact V|]. unfold ordinary_ram. now rewrite P.
  - unfold data_ram,ordinary_ram. rewrite P. split;vm_compute;reflexivity.
Qed.

Require Import EntryMemory CallerRead CallerBytes.
Definition cmd_pointer : mword 64 := Ox"0000000000131000".
Definition points_to_input ram := load 8 ram (uint info_slot) = uint cmd_pointer.

Lemma keep_input_pointer ram :
  points_to_input ram -> points_to_input (link_ram ram).
Proof.
  unfold points_to_input. intro H. rewrite <- H. apply load_preserved_range.
  intros q Bound. apply (proj2 (saved_link_bytes ram)). left.
  change (0x108000 <= q < 0x108000 + Z.of_nat 8) in Bound.
  change (q < 0x13fff0). lia.
Qed.

Theorem read_input_pointer rs ram d :
  ready_at rs -> plain_gpr MemOp_LOAD d -> points_to_input ram ->
  reload ram d (clear_guard rs) cmd_pointer rs (single_read info_slot d)
    (read_trace info_slot cmd_pointer).
Proof.
  intros R D Bytes. apply prepared_read;try assumption.
  - vm_compute. reflexivity.
  - exact (info_read_walk _ _ _ R D eq_refl).
  - exact (info_readable _ eq_refl).
Qed.
Print Assumptions info_facts.
Print Assumptions info_read_walk.
Print Assumptions info_readable.
Print Assumptions keep_input_pointer.
Print Assumptions read_input_pointer.
