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
Require Import EntryWrite EntryCall.
Require Import EntryDecode ScanEntry OutputReturn.
Definition wrapper_entry t :=
  ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
  sp t = Ox"0000000000140000" /\ register_lookup R30 t = runtime_link /\
  register_lookup _PC t = Ox"00000000001029F8" /\ fetched t (wrapper_word 0).

Lemma start_wrapper rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = Ox"0000000000140000" -> register_lookup _PC rs = Ox"00000000001000EC" ->
  (exists t, call_wrapper rs t) /\ forall t, call_wrapper rs t -> wrapper_entry t.
Proof.
  intros R E S P.
  pose proof (fun t => call_wrapper_iff rs t (proj1 (proj1 R)) P E) as K.
  split;[eexists;apply K;reflexivity|]. intros t H. apply K in H. subst t.
  unfold wrapper_entry,startup_call_state,clear_branch,reset.
  split;[preserve_ready;exact R|]. unfold sp,fetched. simplify_regs.
  split;[exact E|]. split;[exact S|]. split;[reflexivity|]. split;[reflexivity|vm_compute;reflexivity].
Qed.

Theorem first_save x y ram t :
  wrapper_entry t ->
  (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
  forall z, sexec t (write_reg __BranchTaken false) z tt ->
    stage (entry_result x y ram (mark_pair 647 z)) (reset z)
      (__DecodeA64 (uint (register_lookup _PC t)) (wrapper_word 0))
      (cons (Name SEE) nil).
Proof.
  intros (R&E&S&LR&P&F). split;[eexists;apply clear_step;reflexivity|].
  intros z H. apply clear_step in H. subst z. apply decode_save.
  - unfold clear_branch. preserve_ready. exact R.
  - unfold sp,clear_branch. simplify_regs. exact S.
  - unfold clear_branch. simplify_regs. exact LR.
Qed.
Print Assumptions start_wrapper.
Print Assumptions first_save.
