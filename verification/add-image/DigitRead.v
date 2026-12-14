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

Require Import DigitWindow EntryBuffer Request.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Lemma nth_memory n ram base i :
  (i < n)%nat ->
  List.nth i (DiagnosticBytes.bytes ram base n) 0 = ram (base + Z.of_nat i).
Proof.
  revert base i. induction n;intros base i Bound;[lia|].
  destruct i;cbn [DiagnosticBytes.bytes List.nth].
  - now rewrite Z.add_0_r.
  - rewrite IHn by lia. f_equal. lia.
Qed.

Lemma encode_octets n u :
  List.Forall (fun b => 0 <= b < 256) (Request.encode n u).
Proof.
  revert u. induction n;intro u;[constructor|].
  cbn [Request.encode]. apply List.Forall_app. split;[apply IHn|].
  constructor;[pose proof (Z.mod_pos_bound u 2 ltac:(lia));lia|constructor].
Qed.

Definition request_octet x y i : mword 8 :=
  Z_to_bv 8 (List.nth i (Request.request x y) 0).
Lemma request_octet_value x y i :
  uint (request_octet x y i) = List.nth i (Request.request x y) 0.
Proof.
  assert (Bytes:List.Forall (fun b => 0 <= b < 256) (Request.request x y)).
  { unfold Request.request,Request.bits. rewrite !List.Forall_app.
    repeat split;try apply encode_octets. constructor;[lia|constructor]. }
  rewrite octet_unsigned. unfold request_octet. rewrite Z_to_bv_unsigned.
  apply Z.mod_small. change (0 <= List.nth i (Request.request x y) 0 < 256).
  destruct (Nat.lt_ge_cases i (List.length (Request.request x y))) as [In|Out].
  - rewrite List.Forall_forall in Bytes. apply Bytes. apply List.nth_In. exact In.
  - rewrite List.nth_overflow by assumption. lia.
Qed.

Lemma command_value x y ram i :
  request_buffer x y ram -> (i <= 128)%nat ->
  ram (uint (request_at i)) = uint (request_octet x y i).
Proof.
  intros Buffer Bound. rewrite request_octet_value,<- Buffer.
  rewrite nth_memory by lia.
  unfold request_at. rewrite (proj1 (window_facts _ _ (request_window _ Bound))). reflexivity.
Qed.
Lemma command_walk rs d i : ready_at rs -> plain_gpr MemOp_LOAD d ->
  (i <= 128)%nat -> walk_for MemOp_LOAD rs (request_at i) d.
Proof.
  intros (_&R&_&W&F) D L.
  destruct (window_facts _ _ (request_window i L)) as (_&_&A&T&S).
  split;[|split;[exact R|split;[exact W|split;[exact D|now split]]]].
  destruct R as (U&Labels&Tr&_).
  assert (N:no_d128 rs) by (unfold no_d128; rewrite F; exact core_d128).
  eapply prefix_reads;[apply lower_request;exact A|exact (lower_walk _ N Tr F U Labels)].
Qed.

Theorem command_octet x y rs ram d i :
  ready_at rs -> plain_gpr MemOp_LOAD d -> request_buffer x y ram ->
  (i <= 128)%nat ->
  stage (loaded_octet rs ram (request_at i) d (request_octet x y i)) rs
    (single_octet (request_at i) d) (cons (Name InGuardedPage) nil).
Proof.
  intros R D S L.
  destruct (ready_clear _ R) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_&Endian&_).
  destruct (valid_fields _ (proj1 R)) as (_&P&_).
  apply read_octet;try assumption.
  - apply aligned_iff;[lia|apply Z.mod_1_r].
  - exact (command_walk rs d i R D L).
  - exact (proj1 (proj2 (window_facts _ _ (request_window i L)))).
  - exact (clean_any_size 1 _ _ D (running_profile _ Route Run) _).
  - exact (command_value x y ram i S L).
Qed.
Print Assumptions nth_memory.
Print Assumptions encode_octets.
Print Assumptions request_octet_value.
Print Assumptions command_value.
Print Assumptions command_walk.
Print Assumptions command_octet.
