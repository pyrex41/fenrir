(* Return from the location helper with the actual post-store registers. *)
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
Definition call_write rs last :=
  exists t, console_path rs t /\
    fragment (ranged (page_writes (Name R8))) write_number t last.
Definition at_write rs := pc_next (numbered (clear_branch (write_state rs))).

Lemma call_write_iff rs last :
  ready_at rs -> register_lookup _PC rs = Ox"00000000001022A0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (call_write rs last <-> last = at_write rs).
Proof.
  intros R P E.
  pose proof (proj1 (proj1 (proj1 R))) as U.
  assert (K:forall s, console_path rs s <-> s = write_state rs)
    by (intro s; exact (console_path_iff _ _ U P E)).
  assert (F:fragment (ranged (page_writes (Name R8))) write_number (write_state rs) last
     <-> last = at_write rs).
  { rewrite (fragment_step _ _ _ _ (numbered (clear_branch (write_state rs)))).
    - unfold pc_after,at_write,numbered,reset,clear_branch. simplify_regs. reflexivity.
    - unfold fetched. expand_console. vm_compute. reflexivity.
    - intro pc. apply number_safe.
    - intros pc s. apply number_step.
    - unfold numbered. expand_console. exact E. }
  split.
  - intros (s&A&B). apply K in A. subst s. now apply F.
  - intro H. exists (write_state rs). split;[apply K;reflexivity|now apply F].
Qed.

Definition write_arguments rs last :=
  ready_at last /\ fetched last write_boundary /\
  uint (register_lookup R8 last) = 64 /\ uint (register_lookup R0 last) = 1 /\
  register_lookup R1 last = register_lookup R0 rs /\
  register_lookup R2 last = register_lookup R1 rs /\
  register_lookup R30 last = register_lookup R30 rs /\ sp last = sp rs.

Theorem console_request rs :
  ready_at rs -> uint (register_lookup _PC rs) = Loaded.console ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last, call_write rs last) /\
  forall last, call_write rs last -> write_arguments rs last.
Proof.
  intros R P E.
  assert (PC:register_lookup _PC rs = Ox"00000000001022A0").
  { apply stdpp.bitvector.definitions.bv_eq. rewrite word_unsigned in P. exact P. }
  split;[eexists;apply (call_write_iff _ _ R PC E);reflexivity|].
  intros last H. apply (call_write_iff _ _ R PC E) in H. subst last. split.
  - unfold at_write,numbered,write_state,fd_state,buf_state,len_state,pc_next,to_write,
      with_fd,with_buffer,with_length,reset,clear_branch. preserve_ready. exact R.
  - unfold fetched,at_write,numbered,sp. expand_console.
    split;[vm_compute;reflexivity|]. now repeat split.
Qed.
Print Assumptions call_write_iff.
Print Assumptions console_request.

Definition requested_bytes (ram:memory) last :=
  DiagnosticBytes.bytes ram (uint (register_lookup R1 last))
    (Z.to_nat (uint (register_lookup R2 last))).

Lemma prefix_request l ram rs :
  prefix_ready l ram rs ->
  (exists last, call_write rs last) /\
  forall last, call_write rs last ->
    write_arguments rs last /\ requested_bytes ram last = Loaded.prefix /\
    uint (register_lookup R30 last) = Application.addr 38 /\ sp last = frame l.
Proof.
  intros (R&E&P&LR&S&_&_&Data).
  destruct (console_request rs R P E) as (A&B).
  split;[exact A|]. intros last H. pose proof (B last H) as W.
  split;[exact W|]. destruct W as (_&_&_&_&Ptr&Len&Link&Stack).
  unfold requested_bytes. rewrite Ptr,Len,Link,Stack. now auto.
Qed.
Print Assumptions prefix_request.
