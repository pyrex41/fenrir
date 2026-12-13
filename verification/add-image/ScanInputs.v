(* Supply the scan invariant with the bytes preserved across delivery. *)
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

Definition scan_inputs ram :=
  strings ram /\ forall rs d i, ready_at rs -> plain_gpr MemOp_LOAD d ->
  (i <= List.length Application.site)%nat ->
  stage (loaded_octet rs ram (at_index i) d (image_octet i)) rs
    (single_octet (at_index i) d) (cons (Name InGuardedPage) nil).

Definition through_scan_entry write l ram rs s m :=
  through_delivery write l ram rs s m /\
  let t := mark_pair 616 rs in
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
    forall endreg, finish_report z endreg ->
    forall next, error_branch endreg next ->
    forall c, first_console next c ->
    forall req, call_write c req ->
    forall last out n chunk, written write after req last out n chunk ->
      scan_inputs out /\ (exists r, locate last r) /\
      forall r, locate last r -> enter_scan l out r.

Theorem sample_scan_entry x y ram write :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram -> full_write write ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_scan_entry write l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial Full l path.
  destruct (sample_delivery x y ram write X Y O Initial Full) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W.
  split;[|exact (scan_after_delivery _ _ _ _ _ _ D target U z Z endreg End next N c K req Run last out n chunk W)].
  destruct D as (C&Delivery).
  destruct (proj2 (proj2 (Delivery target U z Z endreg End next N c K) req Run)
    last out n chunk W) as (_&Mem&_).
  destruct (proj2 (proj1 (proj1 (proj1 (proj1 (proj1 C))))) target U) as (_&_&_&_&Other&_).
  destruct (two_views x y) as (L&_).
  assert (S:strings out) by (rewrite Mem; exact (preserve_strings _ _ _ _ after L Initial Other)).
  split;[exact S|]. intros r d i R G Bound. exact (index_read _ _ _ _ R G S Bound).
Qed.
Print Assumptions sample_scan_entry.
