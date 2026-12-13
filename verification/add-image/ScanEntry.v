(* The counter starts at zero immediately after the source pointer load. *)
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
Require Import LocationFinish LocationWord LocateAfterPrefix.

Require Import LocationDecode.

Require Import LocationPath SailCheckMark.

Require Import ScanStart.

Definition scan_entry l s :=
  (exists u, increment (source_loaded s) u) /\
  forall u, increment (source_loaded s) u ->
    (exists last, start_count u last) /\
    forall last, start_count u last -> count_ready l last.

Lemma advance_source l rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = frame l -> uint (register_lookup _PC rs) = Application.addr 39 ->
  scan_entry l (mark_pair 630 (clear_branch rs)).
Proof.
  intros R E Stack PC.
  assert (P: register_lookup _PC rs = Ox"0000000000102A94").
  { apply stdpp.bitvector.definitions.bv_eq. rewrite word_unsigned in PC. exact PC. }
  set (s := source_loaded (mark_pair 630 (clear_branch rs))).
  assert (Enc:register_lookup __ThisInstrEnc s = __A64).
  { unfold s,source_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. exact E. }
  assert (K:forall u, increment s u <-> u = pc_next s).
  { intro u. rewrite (move_pc _ _ Enc). unfold pc_after,s,source_loaded,clear_guard,
      mark_pair,reset,clear_branch. simplify_regs. reflexivity. }
  split;[eexists;apply K;reflexivity|]. intros u H. apply K in H. subst u.
  apply begin_count.
  - unfold pc_next,s,source_loaded,clear_guard,mark_pair,reset,clear_branch. preserve_ready. exact R.
  - unfold pc_next. simplify_regs. exact Enc.
  - unfold sp,pc_next,s,source_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. exact Stack.
  - unfold pc_next,s,source_loaded. simplify_regs. reflexivity.
  - unfold pc_next,s,source_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. rewrite P. reflexivity.
Qed.

Definition enter_scan l ram rs :=
  fetched rs (wrapper_word 39) /\
  (exists z, sexec rs (write_reg __BranchTaken false) z tt) /\
  forall z, sexec rs (write_reg __BranchTaken false) z tt ->
    stage (fun s m => source_read ram (mark_pair 630 z) s m /\ scan_entry l s)
      (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 39))
      (cons (Name SEE) nil).

Theorem enter_from_slot l ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  sp rs = frame l -> uint (register_lookup _PC rs) = Application.addr 39 ->
  uint (register_lookup R0 rs) + 88 = Image.slot -> fetched rs (wrapper_word 39) ->
  load 8 ram Image.slot = Image.message -> enter_scan l ram rs.
Proof.
  intros R E S P B F Bytes. split;[exact F|]. split;[eexists;apply clear_step;reflexivity|].
  intros z H. apply clear_step in H. subst z.
  eapply refine_stage;[apply decode_source|].
  - unfold clear_branch. preserve_ready. exact R.
  - unfold clear_branch. simplify_regs. exact B.
  - exact Bytes.
  - intros s m C. split;[exact C|]. destruct C as ((->&_)&_).
    exact (advance_source l rs R E S P).
Qed.
Print Assumptions advance_source.
Print Assumptions enter_from_slot.
