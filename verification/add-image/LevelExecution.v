(* Thread the actual four-byte request and successful reply through return. *)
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
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import LevelWord LevelStore.
Require Import IssueLevel ByteWrite StoreReturn QuietMemory FourWrite.
Require Import LevelStage OptionReturn SailGuarded SetterProjection QuietSetter.
Require Import AfterLevel SetterPath SetterPage SetterCall QuietMove.
Require Import WidthRun SetterFragments.
Definition request_ram (n:N) (r:Interface.WriteReq.t n) (ram:memory) :=
  store (N.to_nat n) ram (uint (Interface.WriteReq.pa r : mword 56))
    (definitions.bv_unsigned (Interface.WriteReq.value r)).
Definition word_run := @width_run 4%N request_ram unit.

Lemma level_exact rs ram pc out last :
  stage (level_event ram (mark_pair 648 rs)) (reset rs)
    (__DecodeA64 pc level_word) (cons (Name SEE) (cons (Name InGuardedPage) nil)) ->
  (word_run ram (reset rs) (__DecodeA64 pc level_word) out last tt <->
   last = clear_guard (mark_pair 648 rs) /\ out = set_level ram 0).
Proof.
  intro H. unfold word_run.
  eapply width_exact;[exact H|].
  intros s m (->&d&rest&D&Store&->&Idle).
  destruct Store as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  assert (U: uint (Interface.WriteReq.value r : mword 32) = definitions.bv_unsigned (Interface.WriteReq.value r)).
  { rewrite Val. reflexivity. }
  rewrite U in Out.
  change (set_level ram 0 = request_ram 4%N r ram) in Out.
  unfold finish_level,bind0. split.
  - intro Run. apply width_invert in Run. destruct Run as (_&b&Rest).
    rewrite Reply in Rest. apply width_invert in Rest.
    change (word_run (request_ram 4%N r ram) (clear_guard (mark_pair 648 rs))
      (if register_lookup SPESampleInFlight (clear_guard (mark_pair 648 rs))
       then SPESampleGeneralPurposeLoadStore tt else returnM tt) out last tt) in Rest.
    rewrite Idle in Rest.
    apply width_invert in Rest. destruct Rest as (A&_&B).
    split;[exact A|now rewrite B,Out].
  - intros (->&->). eapply OWrite with (b:=None). rewrite Reply,Out.
    apply OGet. rewrite Idle. constructor.
Qed.
Print Assumptions level_exact.

Definition level_execution rs ram out last :=
  fetched rs level_word /\ exists z t u,
    sexec rs (write_reg __BranchTaken false) z tt /\
    word_run ram (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) level_word) out t tt /\
    increment t u /\ OptionReturn.option_return u last.

Lemma tail_execution rs ram :
  setter_tail rs ram ->
  (exists out last, level_execution rs ram out last) /\
  forall out last, level_execution rs ram out last ->
    out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out.
Proof.
  intros (F&(z&Z)&All).
  split.
  - destruct (All z Z) as (Stage&_&(u&U)&Next).
    destruct (Next u U) as ((last&Ret)&_).
    exists (set_level ram 0),last. split;[exact F|].
    exists z,(level_done rs),u. split;[exact Z|]. split;[|now split].
    apply (level_exact _ _ _ _ _ Stage). apply clear_step in Z. subst z. now split.
  - intros out last (_&a&t&u&A&Run&U&Ret).
    destruct (All a A) as (Stage&_&_&Next).
    apply (level_exact _ _ _ _ _ Stage) in Run.
    destruct Run as (->&->). apply clear_step in A. subst a.
    split;[reflexivity|exact (proj2 (Next u U) last Ret)].
Qed.
Print Assumptions tail_execution.

Definition setter_execution rs ram out last :=
  exists mid page, setter_path rs mid /\ page_fragment mid page /\
    level_execution page ram out last.

Theorem setter_execution_exact rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists out last, setter_execution rs ram out last) /\
  forall out last, setter_execution rs ram out last ->
    out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out.
Proof.
  intros R P E. destruct (setter_fragments rs ram R P E) as ((mid&M)&All).
  split.
  - destruct (All mid M) as ((page&S)&Tail).
    destruct (proj1 (tail_execution _ _ (Tail page S))) as (out&last&H).
    exists out,last,mid,page. split;[exact M|]. split;assumption.
  - intros out last (m&p&A&B&C).
    exact (proj2 (tail_execution _ _ (proj2 (All m A) p B)) out last C).
Qed.
Print Assumptions setter_execution_exact.

Lemma reject_stale_level rs ram last :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  log_level ram <> 0 -> ~ setter_execution rs ram ram last.
Proof.
  intros R P E N Run.
  pose proof (proj1 (proj2 (setter_execution_exact rs ram R P E) ram last Run)) as H.
  apply N. rewrite H. apply level_readback.
Qed.

Lemma reject_wrong_width n (r:Interface.WriteReq.t n) k ram rs out last :
  n <> 4%N ->
  ~ word_run ram rs (Interface.Next (Interface.MemWrite n r) k) out last tt.
Proof.
  intros N Run. apply width_invert in Run. exact (N (proj1 Run)).
Qed.
Print Assumptions reject_stale_level.
Print Assumptions reject_wrong_width.
