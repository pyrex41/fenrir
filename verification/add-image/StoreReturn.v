(* One byte at the current command cursor. *)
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

Require Import FormatIssue ByteReply OutputRun ScanReply ByteWrite ResultStore.

Lemma stage_three A B C D rs P Q (m:Mon A)
    (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) ws :
  stage P rs m ws ->
  (forall s rest, P s rest -> Q s (rest >>= f >>= g >>= h)) ->
  stage Q rs (m >>= f >>= g >>= h) ws.
Proof.
  intros S K. induction S;[apply Stop;now apply K|now apply Inspect|now apply Update|apply Resolve;auto].
Qed.

Definition emitted rs ram (p:mword 64) v t m :=
  t = clear_guard rs /\ forall out last,
    output_run ram t m out last tt <->
      last = t /\ out = replace_byte ram (uint p) (uint (v:mword 8)).
Lemma idle_return rs ram (k:bool -> Mon unit) out last :
  register_lookup SPESampleInFlight rs = false -> k false = returnM tt ->
  (output_run ram rs (read_reg SPESampleInFlight >>= k) out last tt <->
   last = rs /\ out = ram).
Proof.
  intros F K. split.
  - intro Run. apply output_invert in Run.
    change (output_run ram rs (k (register_lookup SPESampleInFlight rs)) out last tt) in Run.
    rewrite F,K in Run. apply output_invert in Run. destruct Run as (A&_&B). now split.
  - intros (->&->). apply OGet. rewrite F,K. constructor.
Qed.
Print Assumptions idle_return.
Lemma finish_store rs ram p d v :
  ready_at rs ->
  stage (stored_byte rs ram p d v) rs (Mem_set p 1 d v)
    (cons (Name InGuardedPage) nil) ->
  stage (emitted rs ram p v) rs (emit_at p d v)
    (cons (Name InGuardedPage) nil).
Proof.
  intros Ready H.
  destruct (valid_fields _ (proj1 (ready_clear _ Ready))) as (_&_&(_&_&F)&_).
  unfold emit_at,bind0.
  eapply stage_three;[exact H|].
  intros t rest (->&Store).
  destruct Store as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  assert (W:apply_write r ram = replace_byte ram (uint p) (uint v)).
  { unfold apply_write. rewrite Pa,Val,(proj2 (proj2 Addr)),octet_unsigned. reflexivity. }
  split;[reflexivity|]. intros out last. split.
  - intro Run. apply output_invert in Run. destruct Run as (_&b&Rest).
    rewrite Reply,W in Rest.
    exact (proj1 (idle_return _ _ (fun flag => if flag then SPESampleGeneralPurposeLoadStore tt else returnM tt) out last F eq_refl) Rest).
  - intros (->&->). eapply OWrite with (b:=None). rewrite W,Reply.
    exact (proj2 (idle_return _ _ (fun flag => if flag then SPESampleGeneralPurposeLoadStore tt else returnM tt) _ _ F eq_refl) (conj eq_refl eq_refl)).
Qed.
Print Assumptions stage_three.
Print Assumptions finish_store.
