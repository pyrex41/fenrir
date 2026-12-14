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
Require Import EntryMemory EntryStage.
Require Import OutputReturn Request.
Lemma before_slot_bytes n ram p :
  p + Z.of_nat n <= uint caller_slot ->
  DiagnosticBytes.bytes (link_ram ram) p n = DiagnosticBytes.bytes ram p n.
Proof.
  revert p. induction n;intros p H;[reflexivity|].
  cbn [DiagnosticBytes.bytes]. rewrite (proj2 (saved_link_bytes ram) p) by (left;lia).
  rewrite IHn by lia. reflexivity.
Qed.

Definition request_buffer x y ram :=
  DiagnosticBytes.bytes ram (cmd (sample_layout x y)) 129 = Request.request x y.
Lemma preserved_request x y ram :
  I64 x -> I64 y -> request_buffer x y ram ->
  request_buffer x y (link_ram ram) /\
  Request.parse (DiagnosticBytes.bytes (link_ram ram) (cmd (sample_layout x y)) 129) = Some (x,y).
Proof.
  intros X Y Buffer. unfold request_buffer in *.
  rewrite before_slot_bytes by (change (0x131000 + 129 <= 0x13fff0);lia).
  rewrite Buffer. split;[reflexivity|exact (proj2 (Request.placement _ _ X Y))].
Qed.
Theorem runtime_on_saved_memory x y ram write :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram -> full_write write ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_runtime write l (link_ram ram) rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial Full.
  exact (sample_runtime x y (link_ram ram) write X Y O
    (save_keeps_strings ram Initial) Full (proj1 (saved_link_bytes ram))).
Qed.
Print Assumptions before_slot_bytes.
Print Assumptions preserved_request.
Print Assumptions runtime_on_saved_memory.
