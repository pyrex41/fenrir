(* Read the command pointer from the incoming information block. *)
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

Require Import LocationRead.
Require Import InputRead InputStage.
Require Import InputFinish InputWord EntryParser.
Require Import InputDecode InputAdvance EntryPath EntryCall EntryDecode EntryWrite EntryMemory.
Definition enter_command ram rs :=
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    stage (fun s m => command_read ram (mark_pair 630 z) s m /\ to_command s)
      (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 1))
      (cons (Name SEE) nil).

Lemma input_access ram rs :
  parser_ready rs -> points_to_input ram -> enter_command ram rs.
Proof.
  intros Ready Bytes. pose proof Ready as (R&E&S&B&P&F).
  split;[eexists;apply clear_step;reflexivity|].
  intros z H. apply clear_step in H. subst z.
  eapply refine_stage;[apply decode_input|].
  - unfold clear_branch. preserve_ready. exact R.
  - unfold clear_branch. simplify_regs. exact B.
  - exact Bytes.
  - intros s m C. split;[exact C|]. destruct C as (->&_).
    exact (advance_input rs Ready).
Qed.

Definition after_link ram s :=
  to_parser s /\ forall u, increment (link_saved s) u -> enter_command (link_ram ram) u.
Theorem startup_to_command x y ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = Ox"0000000000140000" -> register_lookup _PC rs = Ox"00000000001000EC" ->
  register_lookup R0 rs = Ox"0000000000108000" ->
  points_to_input ram -> (exists t, call_wrapper rs t) /\
  forall t, call_wrapper rs t ->
    wrapper_entry t /\ (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
    forall z, sexec t (write_reg __BranchTaken false) z tt ->
      stage (fun s m => entry_result x y ram (mark_pair 647 z) s m /\ after_link ram s)
        (reset z) (__DecodeA64 (uint (register_lookup _PC t)) (wrapper_word 0))
        (cons (Name SEE) nil).
Proof.
  intros R E S P B Info.
  destruct (startup_to_parser x y ram rs R E S P B) as (A&D).
  split;[exact A|]. intros t Call. destruct (D t Call) as (W&Start&Steps).
  split;[exact W|]. split;[exact Start|]. intros z H.
  eapply refine_stage;[exact (Steps z H)|]. intros s m (Save&Next).
  split;[exact Save|]. split;[exact Next|]. intros u Advance.
  exact (input_access _ _ (proj2 Next u Advance) (keep_input_pointer ram Info)).
Qed.
Print Assumptions input_access.
Print Assumptions startup_to_command.
