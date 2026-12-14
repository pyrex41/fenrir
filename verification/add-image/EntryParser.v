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
Require Import EntryPath.
Definition parser_ready rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = caller_slot /\ register_lookup R0 rs = Ox"0000000000108000" /\
  register_lookup _PC rs = Ox"00000000001029FC" /\ fetched rs (wrapper_word 1).
Definition to_parser s :=
  (exists u, increment (link_saved s) u) /\
  forall u, increment (link_saved s) u -> parser_ready u.

Lemma advance_save t :
  wrapper_entry t -> register_lookup R0 t = Ox"0000000000108000" ->
  to_parser (mark_pair 647 (clear_branch t)).
Proof.
  intros (R&E&S&LR&P&F) B.
  set (s:=link_saved (mark_pair 647 (clear_branch t))).
  assert (Enc:register_lookup __ThisInstrEnc s = __A64).
  { unfold s,link_saved,clear_guard,mark_pair,reset,clear_branch. simplify_regs. exact E. }
  assert (K:forall u, increment s u <-> u = pc_next s).
  { intro u. rewrite (move_pc _ _ Enc). unfold pc_after,s,link_saved,clear_guard,
      mark_pair,reset,clear_branch. simplify_regs. reflexivity. }
  split;[eexists;apply K;reflexivity|]. intros u H. apply K in H. subst u.
  unfold parser_ready,pc_next,s,link_saved,clear_guard,mark_pair,reset,clear_branch.
  split;[preserve_ready;exact R|]. unfold sp,fetched. simplify_regs. rewrite P.
  split;[exact E|]. split;[reflexivity|]. split;[exact B|]. vm_compute. now repeat split.
Qed.

Theorem startup_to_parser x y ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = Ox"0000000000140000" -> register_lookup _PC rs = Ox"00000000001000EC" ->
  register_lookup R0 rs = Ox"0000000000108000" ->
  (exists t, call_wrapper rs t) /\
  forall t, call_wrapper rs t ->
    wrapper_entry t /\ (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
    forall z, sexec t (write_reg __BranchTaken false) z tt ->
      stage (fun s m => entry_result x y ram (mark_pair 647 z) s m /\ to_parser s)
        (reset z) (__DecodeA64 (uint (register_lookup _PC t)) (wrapper_word 0))
        (cons (Name SEE) nil).
Proof.
  intros R E S P B. destruct (start_wrapper rs R E S P) as (Exists&All).
  split;[exact Exists|]. intros t Call. pose proof (All t Call) as W.
  assert (Info:register_lookup R0 t = Ox"0000000000108000").
  { apply (call_wrapper_iff _ _ (proj1 (proj1 R)) P E) in Call.
    rewrite Call. unfold startup_call_state,reset,clear_branch. simplify_regs. exact B. }
  destruct (first_save x y ram t W) as (A&D).
  split;[exact W|]. split;[exact A|]. intros z H.
  eapply refine_stage;[exact (D z H)|]. intros s m Save.
  split;[exact Save|]. destruct Save as (->&_).
  apply clear_step in H. subst z. exact (advance_save t W Info).
Qed.
Print Assumptions advance_save.
Print Assumptions startup_to_parser.
