(* Contract for a console reply, including partial writes. *)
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

(* A boundary contract, not a derivation of host behavior from Sail.
   The count is signed. A partial write contributes only its prefix. *)
Definition host_count (write:host) ram rs :=
  write (uint (register_lookup R0 rs)) (requested_bytes ram rs).
Definition accepted_chunk (bs:list Z) n := List.firstn (Z.to_nat n) bs.
Definition reply_state rs n :=
  pc_next (register_set R0 (SailJoin.word n) rs).

Inductive console_reply (write:host) (ram:memory) (rs:regstate) :
  regstate -> memory -> Z -> list Z -> Prop :=
| Reply n :
    fetched rs write_boundary ->
    register_lookup _PC rs = Ox"0000000000102990" ->
    uint (register_lookup R8 rs) = 64 ->
    uint (register_lookup R0 rs) = 1 ->
    host_count write ram rs = n -> I64 n ->
    n <= Z.of_nat (List.length (requested_bytes ram rs)) ->
    console_reply write ram rs (reply_state rs n) ram n
      (accepted_chunk (requested_bytes ram rs) n).

Lemma reply_exact write ram rs next out n chunk :
  console_reply write ram rs next out n chunk ->
  next = reply_state rs n /\ out = ram /\ sint (register_lookup R0 next) = n /\
  n = host_count write ram rs /\ chunk = accepted_chunk (requested_bytes ram rs) n.
Proof.
  intro H. destruct H as [n F P N D Eq I B].
  unfold reply_state,pc_next. simplify_regs. rewrite (embed _ I). now repeat split.
Qed.

Lemma reply_short write ram rs next out n chunk :
  console_reply write ram rs next out n chunk ->
  n < Z.of_nat (List.length (requested_bytes ram rs)) ->
  (0 < List.length (requested_bytes ram rs))%nat ->
  chunk <> requested_bytes ram rs.
Proof.
  intros H Bound Pos. destruct H. unfold accepted_chunk. intro E.
  apply (f_equal (@List.length Z)) in E. rewrite List.firstn_length in E. lia.
Qed.

Lemma write_reached c rs :
  ready_at c -> uint (register_lookup _PC c) = Loaded.console ->
  register_lookup __ThisInstrEnc c = __A64 -> call_write c rs ->
  register_lookup _PC rs = Ox"0000000000102990" /\ register_lookup __ThisInstrEnc rs = __A64.
Proof.
  intros R P E Run.
  assert (PC:register_lookup _PC c = Ox"00000000001022A0").
  { apply stdpp.bitvector.definitions.bv_eq. rewrite word_unsigned in P. exact P. }
  apply (call_write_iff _ _ R PC E) in Run. subst rs.
  unfold at_write,numbered. expand_console. now split.
Qed.
Print Assumptions reply_exact.
Print Assumptions reply_short.
Print Assumptions write_reached.

Lemma full_reply write ram c rs :
  full_write write -> write_arguments c rs ->
  register_lookup _PC rs = Ox"0000000000102990" ->
  (List.length (requested_bytes ram rs) <= 64)%nat ->
  let bs := requested_bytes ram rs in let count := Z.of_nat (List.length bs) in
  (exists next, console_reply write ram rs next ram count bs) /\
  forall next out n chunk, console_reply write ram rs next out n chunk ->
    next = reply_state rs count /\ out = ram /\ n = count /\ chunk = bs.
Proof.
  intros W (_&F&N&D&_) P L bs count.
  assert (Result:host_count write ram rs = count) by
    (unfold host_count;rewrite D;exact (W _ L)).
  assert (All:accepted_chunk bs count = bs).
  { unfold accepted_chunk,count. rewrite Nat2Z.id. apply List.firstn_all. }
  split.
  - exists (reply_state rs count).
    replace bs with (accepted_chunk bs count) at 1 by exact All.
    apply Reply;try assumption.
    + unfold I64,count,bs. lia.
    + unfold count,bs. lia.
  - intros next out n chunk H.
    destruct (reply_exact _ _ _ _ _ _ _ H) as (Next&Mem&_&Eq&Bytes).
    rewrite Result in Eq. subst n. rewrite Bytes. now repeat split.
Qed.
Print Assumptions full_reply.
