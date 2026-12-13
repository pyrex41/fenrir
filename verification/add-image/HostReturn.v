(* Resume the wrapper after either console call. *)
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

Definition written write ram rs last out n chunk :=
  exists next, console_reply write ram rs next out n chunk /\ console_return next last.

Definition resumed second rs last n :=
  ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
  register_lookup _PC last = resume_pc second /\
  sint (register_lookup R0 last) = n /\ sp last = sp rs.

Lemma return_after_reply second write ram rs next out n chunk :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R30 rs = resume_pc second ->
  console_reply write ram rs next out n chunk ->
  (exists last, console_return next last) /\
  forall last, console_return next last -> resumed second rs last n.
Proof.
  intros R E L H. pose proof (reply_exact _ _ _ _ _ _ _ H) as (_&_&Count&_).
  destruct H as [n Fetch PC Num Fd W I Bound].
  assert (A:ready_at (reply_state rs n)).
  { unfold reply_state,pc_next. preserve_ready. exact R. }
  assert (K:forall last, console_return (reply_state rs n) last <->
    last = console_back second (clear_branch (reply_state rs n))).
  { intro last. apply console_return_iff; [exact (proj1 (proj1 A))| | |];
      unfold reply_state,pc_next; simplify_regs; [exact L|rewrite PC; reflexivity|exact E]. }
  split;[eexists;apply K;reflexivity|].
  intros last End. apply K in End. subst last. split.
  - unfold console_back,reset,clear_branch. preserve_ready. exact A.
  - unfold console_back,reset,clear_branch,sp. simplify_regs.
    split;[unfold reply_state,pc_next;simplify_regs;exact E|].
    split;[reflexivity|]. split;[exact Count|].
    unfold reply_state,pc_next. simplify_regs. reflexivity.
Qed.

Theorem complete_write second write ram c rs :
  full_write write -> ready_at c -> uint (register_lookup _PC c) = Loaded.console ->
  register_lookup __ThisInstrEnc c = __A64 ->
  call_write c rs -> register_lookup R30 rs = resume_pc second ->
  (List.length (requested_bytes ram rs) <= 64)%nat ->
  let bs := requested_bytes ram rs in let count := Z.of_nat (List.length bs) in
  (exists last, written write ram rs last ram count bs) /\
  forall last out n chunk, written write ram rs last out n chunk ->
    resumed second rs last count /\ out = ram /\ n = count /\ chunk = bs.
Proof.
  intros W R P E Run LR Len bs count.
  destruct (write_reached _ _ R P E Run) as (PC&Enc).
  pose proof (proj2 (console_request _ R P E) _ Run) as A.
  destruct (full_reply write ram c rs W A PC Len) as ((next&Reply)&All).
  split.
  - destruct (proj1 (return_after_reply second _ _ _ _ _ _ _ (proj1 A) Enc LR Reply))
      as (last&End). exists last,next. now split.
  - intros last out n chunk (t&H&End).
    destruct (All _ _ _ _ H) as (_&Mem&N&Bytes).
    fold bs count in N. split;[rewrite <- N;exact (proj2 (return_after_reply second _ _ _ _ _ _ _ (proj1 A) Enc LR H) last End)|].
    now auto.
Qed.
Print Assumptions return_after_reply.
Print Assumptions complete_write.
