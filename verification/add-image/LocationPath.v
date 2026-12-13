(* Check the pointer load against the wrapper decoder. *)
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

Definition fetch_pointer ram last :=
  (exists s, locate last s) /\
  forall s, locate last s ->
    fetched s (wrapper_word 39) /\
    stage (source_read ram (mark_pair 630 s)) (reset s)
      (__DecodeA64 (uint (register_lookup _PC s)) (wrapper_word 39)) (cons (Name SEE) nil).

Theorem after_delivery write l ram rs s m :
  through_delivery write l ram rs s m ->
  let t := mark_pair 616 rs in
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
    forall endreg, finish_report z endreg ->
    forall next, error_branch endreg next ->
    forall c, first_console next c ->
    forall req, call_write c req ->
    forall last out n chunk, written write after req last out n chunk ->
      fetch_pointer out last.
Proof.
  intros (C&Delivery) t target U after z Z endreg End next N c K req Run last out n chunk W.
  pose proof (Delivery target U z Z endreg End next N c K) as D.
  destruct (locate_after_prefix _ _ _ _ D req Run last out n chunk W) as (Exists&All).
  destruct (proj2 (proj2 D req Run) last out n chunk W) as (_&Mem&_).
  destruct (proj2 (proj1 (proj1 (proj1 (proj1 (proj1 C))))) target U) as (_&_&_&Bytes&_).
  split;[exact Exists|]. intros r Step.
  destruct (All r Step) as (Ready&_&_&_&Base&Fetch). split;[exact Fetch|].
  apply decode_source;[exact Ready|exact Base|]. rewrite Mem. exact Bytes.
Qed.
Print Assumptions after_delivery.
