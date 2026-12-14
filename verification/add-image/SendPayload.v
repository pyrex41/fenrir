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
Require Import HostReply.
Definition payload_ready ram payload c :=
  ready_at c /\ uint (register_lookup _PC c) = Loaded.console /\
  register_lookup __ThisInstrEnc c = __A64 /\
  DiagnosticBytes.bytes ram (uint (register_lookup R0 c))
    (Z.to_nat (uint (register_lookup R1 c))) = payload.

Definition payload_sent write ram rs payload :=
  let count := Z.of_nat (List.length payload) in
  (exists next, console_reply write ram rs next ram count payload) /\
  forall next out n chunk, console_reply write ram rs next out n chunk ->
    next = reply_state rs count /\ out = ram /\ n = count /\ chunk = payload.

Theorem send_payload ram payload c :
  payload_ready ram payload c -> (0 < List.length payload <= 64)%nat ->
  (exists rs, call_write c rs) /\ forall rs, call_write c rs ->
    write_arguments c rs /\ requested_bytes ram rs = payload /\
    register_lookup __ThisInstrEnc rs = __A64 /\
    (forall write, full_write write -> payload_sent write ram rs payload) /\
    (forall write next out n chunk, console_reply write ram rs next out n chunk ->
      n < Z.of_nat (List.length payload) -> chunk <> payload).
Proof.
  intros (R&P&E&Bytes) L.
  destruct (console_request c R P E) as (Run&All).
  split;[exact Run|]. intros rs H.
  pose proof (All rs H) as Args.
  destruct (write_reached c rs R P E H) as (PC&Enc).
  assert (Eq:requested_bytes ram rs = payload).
  { destruct Args as (_&_&_&_&Ptr&Len&_). unfold requested_bytes.
    now rewrite Ptr,Len. }
  split;[exact Args|]. split;[exact Eq|]. split;[exact Enc|]. rewrite <- Eq in L |- *.
  split.
  - intros write W. exact (full_reply write ram c rs W Args PC (proj2 L)).
  - intros write next out n chunk Reply Short.
    exact (reply_short _ _ _ _ _ _ _ Reply Short (proj1 L)).
Qed.
Print Assumptions send_payload.
