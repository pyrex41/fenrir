(* Carry all allowed replies through the compiled byte register update. *)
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

Require Import ScanEntry ScanStart.

Require Import ScanPath ScanValues ScanRead ScanIndex.

Require Import ScanInputs ScanStage ScanReceive.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ScanDecode ScanReply.

Lemma stage_five A B C D E F rs P Q (m:Mon A)
    (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) (j:D -> Mon E)
    (k:E -> Mon F) before after :
  stage P rs m before ->
  (forall s rest, P s rest -> stage Q s (rest >>= f >>= g >>= h >>= j >>= k) after) ->
  stage Q rs (m >>= f >>= g >>= h >>= j >>= k) (List.app before after).
Proof.
  intros S K. induction S;[now apply K|now apply Inspect|now apply Update|apply Resolve;auto].
Qed.

Require Import DigitStage ScanFinish ScanRun.
Definition digit_final rs v := register_set R4 (widened v) (clear_guard rs).
Definition digit_post rs ram p d v t (m:Mon unit) :=
  t = clear_guard rs /\ exists a, good_address p a /\
  byte_step ram p a d v (fun u rest =>
    stage (fun r z => r = digit_final rs v /\ z = returnM tt)
      u rest (cons (Name R4) nil)) t m.

Theorem finish_digit rs ram p d v :
  ready_at rs ->
  stage (loaded_octet rs ram p d v) rs (single_octet p d)
    (cons (Name InGuardedPage) nil) ->
  stage (digit_post rs ram p d v) rs (read_digit p d)
    (cons (Name InGuardedPage) nil).
Proof.
  intros Ready H.
  destruct (valid_fields _ (proj1 (ready_clear _ Ready))) as (_&_&(_&_&F)&_).
  unfold read_digit,bind0,autocast_m.
  eapply stage_five with (before:=cons (Name InGuardedPage) nil) (after:=nil);[exact H|].
  intros t rest (->&a&G&Reply). apply Stop. split;[reflexivity|]. exists a. split;[exact G|].
  destruct Reply as [r k R P V K T Tag Bytes All].
  eapply ReadOctet;[exact R|exact P|exact V|exact K|exact T|exact Tag|exact Bytes|].
  intros w b L.
  eapply stage_five with (before:=nil) (after:=cons (Name R4) nil);[exact (All w b L)|].
  intros u z (->&->). apply Update. apply Inspect. simplify_regs. rewrite F.
  apply Stop. now split.
Qed.
Lemma digit_reply rs ram p d v t m last :
  digit_post rs ram p d v t m ->
  (byte_run ram t m last tt <-> last = digit_final rs v).
Proof.
  intros (_&a&G&H). destruct H as [r k R P V K T Tag Bytes All]. split.
  - intro Run. apply byte_invert in Run.
    destruct Run as (w&b&W&Rest). rewrite P in W.
    destruct (stage_only _ _ _ _ _ _ _ _ (All w b ltac:(rewrite octet_unsigned;exact W)) Rest)
      as (u&z&(->&->)&End).
    apply byte_invert in End. exact (proj1 End).
  - intros ->. eapply BRead with (v:=v) (b:=None);[now rewrite P|].
    eapply stage_result;[exact (All v None Bytes)|].
    intros u z (->&->). constructor.
Qed.
Print Assumptions finish_digit.
Print Assumptions digit_reply.
