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
Definition entry_result x y ram initial s (m:Mon unit) :=
  s = initial /\ exists d, plain_gpr MemOp_STORE d /\
    m = link_rest caller_slot d runtime_link /\
    total (sample_layout x y) (fun q => q) d (link_saved s) (link_ram ram) tt s ram m link_effects.

Lemma decode_save x y ram rs pc :
  ready_at rs -> sp rs = Ox"0000000000140000" -> register_lookup R30 rs = runtime_link ->
  stage (entry_result x y ram (mark_pair 647 rs)) (reset rs)
    (__DecodeA64 pc (wrapper_word 0)) (cons (Name SEE) nil).
Proof.
  intros R Stack LR. rewrite link_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  set (t:=mark_pair 647 rs).
  assert (Ready:ready_at t) by (unfold t,mark_pair,reset;preserve_ready;exact R).
  assert (P:sp t = Ox"0000000000140000") by (unfold t,sp,mark_pair,reset;simplify_regs;exact Stack).
  assert (B:register_lookup R30 t = runtime_link) by (unfold t,mark_pair,reset;simplify_regs;exact LR).
  destruct (proj1 Ready) as (D&S&L&_).
  assert (Inputs:inputs_ok t).
  { apply prepare_pair;[exact D|exact S|rewrite P;vm_compute;reflexivity]. }
  eapply refine_stage;[apply serve_link;[exact (proj1 D)|exact L|exact Inputs|]|].
  - apply can_store;[exact (access_ready _ D S)|].
    change (IsAligned__1 (down (sp t)) 8 = true). rewrite P. vm_compute. reflexivity.
  - intros s m (->&d&A&->).
    change (entry_result x y ram t t (link_rest (down (sp t)) d (register_lookup R30 t))).
    assert (Slot:down (sp t) = caller_slot)
      by (rewrite P;apply stdpp.bitvector.definitions.bv_eq;vm_compute;reflexivity).
    rewrite Slot,B. split;[reflexivity|]. exists d.
    split;[exact A|]. split;[reflexivity|]. exact (execute_save x y t ram d Ready A).
Qed.
Print Assumptions decode_save.
