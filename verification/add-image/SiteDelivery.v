(* Derive the second console request from the measured string length. *)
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

Require Import ScanFinish ScanRun.

Require Import ScanResult ScanDecision ScanIncrement ScanBranch ScanTotal.
Require Import ScanFetch.

Require Import ScanFields.

Require Import ScanIteration.

Require Import ScanLoop ScanLength ScanTrim ScanTrace.
Require Import ScanComplete SiteConsole.

Definition site_ready l c :=
  ready_at c /\ register_lookup __ThisInstrEnc c = __A64 /\
  uint (register_lookup _PC c) = Loaded.console /\
  register_lookup R30 c = resume_pc true /\ sp c = frame l /\
  register_lookup R0 c = source_pointer /\
  uint (register_lookup R1 c) = Z.of_nat (List.length Application.site).

Lemma site_arguments l rs :
  length_ready l rs ->
  (exists c, second_console rs c) /\ forall c, second_console rs c -> site_ready l c.
Proof.
  intros ((R&E&S&B&I&P)&_).
  pose proof (second_console_iff rs) as K.
  split;[eexists;apply (K _ (proj1 (proj1 R)) P E);reflexivity|].
  intros c Run. apply (K _ (proj1 (proj1 R)) P E) in Run. subst c.
  unfold site_ready,site_console_state,reset,clear_branch. split.
  - preserve_ready. exact R.
  - unfold sp. simplify_regs. split;[exact E|]. split;[reflexivity|].
    split;[reflexivity|]. split;[exact S|]. now split.
Qed.

Definition delivered_site write l ram c :=
  (exists req, call_write c req) /\
  forall req, call_write c req ->
    requested_bytes ram req = Application.site /\
    (exists last, written write ram req last ram 46 Application.site) /\
    forall last out n chunk, written write ram req last out n chunk ->
      resumed true req last 46 /\ out = ram /\ n = 46 /\ chunk = Application.site /\
      sp last = frame l /\ fetched last (wrapper_word 46).

Theorem site_delivery l ram write c :
  strings ram -> full_write write -> site_ready l c -> delivered_site write l ram c.
Proof.
  intros Strings Full (R&E&P&Link&Stack&Base&Len).
  destruct (console_request c R P E) as (A&All). split;[exact A|].
  intros req Run. destruct (All req Run) as (_&_&_&_&Ptr&Size&LR&SP).
  assert (Bytes:requested_bytes ram req = Application.site).
  { unfold requested_bytes. rewrite Ptr,Size,Base,Len,Nat2Z.id.
    exact (proj2 (proj2 (diagnostic_buffers ram Strings))). }
  split;[exact Bytes|].
  assert (Bound:(List.length (requested_bytes ram req) <= 64)%nat).
  { rewrite Bytes. change (46 <= 64)%nat. lia. }
  rewrite Link in LR.
  pose proof (complete_write true write ram c req Full R P E Run LR Bound) as K.
  rewrite Bytes in K. destruct K as (Exists&Every). split;[exact Exists|].
  intros last out n chunk W.
  destruct (Every _ _ _ _ W) as (Back&Mem&N&Data).
  split;[exact Back|]. split;[exact Mem|]. split;[exact N|]. split;[exact Data|].
  destruct Back as (_&_&PC&_&S). split;[now rewrite S,SP|].
  unfold fetched. rewrite PC. vm_compute. reflexivity.
Qed.
Print Assumptions site_arguments.
Print Assumptions site_delivery.
