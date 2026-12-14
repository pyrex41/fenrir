(* The wrapper stores the runtime link before parsing the two operands. *)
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
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import EntryWord RuntimeReturn.
Definition link_ram ram := store 8 ram (uint caller_slot) (uint runtime_link).
Lemma caller_writable x y :
  word_ok (sample_layout x y) (uint caller_slot) (uint runtime_link).
Proof.
  change (word_ok (sample_layout x y) 0x13fff0 0x1000f0).
  unfold word_ok,modulus. repeat split; try reflexivity;try lia.
  intros i H. left. cbn [sample_layout stack]. lia.
Qed.

Lemma link_walk rs d : ready_at rs -> plain_gpr MemOp_STORE d ->
  walk_ready rs caller_slot d.
Proof.
  intros (_&R&_&W&F) D.
  destruct caller_facts as (A&T&_&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&L&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U L)].
Qed.

Lemma saved_link_bytes ram :
  load 8 (link_ram ram) (uint caller_slot) = uint runtime_link /\
  (forall q, q < uint caller_slot \/ uint caller_slot + 8 <= q -> link_ram ram q = ram q).
Proof.
  split.
  - apply readback. change (0 <= 0x1000f0 < 256 ^ 8). lia.
  - intros q H. apply unchanged. exact H.
Qed.

Lemma save_keeps_strings ram : strings ram -> strings (link_ram ram).
Proof.
  intros (A&B). destruct (saved_link_bytes ram) as (_&Keep).
  split; intros q Q; [rewrite Keep;[apply A;exact Q|]|rewrite Keep;[apply B;exact Q|]].
  all: left; change (q < 0x13fff0); unfold Image.message,Loaded.app,site_bytes in Q;
    cbn [List.length] in Q; lia.
Qed.
Print Assumptions caller_writable.
Print Assumptions link_walk.
Print Assumptions saved_link_bytes.
Print Assumptions save_keeps_strings.
