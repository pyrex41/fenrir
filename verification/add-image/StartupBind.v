(* Carry the saved caller word through the command pointer read. *)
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
(* Carry any proof about a ready command through the wrapper's first
   store and load. The continuation sees the updated memory. *)
Require Import InputPath.
Definition command_continues (post:memory -> regstate -> Prop) ram rs :=
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    stage (fun s m => command_read ram (mark_pair 630 z) s m /\ to_command s /\
      forall u, increment (input_loaded s) u -> post ram u)
      (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 1))
      (cons (Name SEE) nil).

Definition wrapper_continues (post:memory -> regstate -> Prop) x y ram rs :=
  (exists t, call_wrapper rs t) /\
  forall t, call_wrapper rs t ->
    wrapper_entry t /\ (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
    forall z, sexec t (write_reg __BranchTaken false) z tt ->
      stage (fun s m => entry_result x y ram (mark_pair 647 z) s m /\ to_parser s /\
        forall u, increment (link_saved s) u -> command_continues post (link_ram ram) u)
        (reset z) (__DecodeA64 (uint (register_lookup _PC t)) (wrapper_word 0))
        (cons (Name SEE) nil).

Theorem continue_startup (post:memory -> regstate -> Prop) x y ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = Ox"0000000000140000" -> register_lookup _PC rs = Ox"00000000001000EC" ->
  register_lookup R0 rs = Ox"0000000000108000" -> points_to_input ram ->
  (forall u, command_ready u -> post (link_ram ram) u) ->
  wrapper_continues post x y ram rs.
Proof.
  intros R E S P B Info K.
  destruct (startup_to_command x y ram rs R E S P B Info) as (Start&All).
  split;[exact Start|]. intros t H. destruct (All t H) as (W&Exists&Steps).
  split;[exact W|]. split;[exact Exists|]. intros z Z.
  eapply refine_stage;[exact (Steps z Z)|]. intros s m (Save&Next&Read).
  split;[exact Save|]. split;[exact Next|]. intros u A.
  destruct (Read u A) as (SomeRead&Reads).
  split;[exact SomeRead|]. intros v V.
  eapply refine_stage;[exact (Reads v V)|]. intros a b (Load&Advance).
  split;[exact Load|]. split;[exact Advance|]. intros w T.
  exact (K w (proj2 Advance w T)).
Qed.
Print Assumptions continue_startup.
