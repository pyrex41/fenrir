(* Connect the first write to the overflow path. *)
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

Definition prefix_delivered write l ram c :=
  (exists rs, call_write c rs) /\
  forall rs, call_write c rs ->
    (exists last, written write ram rs last ram 15 Loaded.prefix) /\
    forall last out n chunk, written write ram rs last out n chunk ->
      resumed false rs last 15 /\ out = ram /\ n = 15 /\ chunk = Loaded.prefix /\
      sp last = frame l /\ fetched last (wrapper_word 38).

Lemma deliver_prefix write l ram c :
  full_write write -> prefix_ready l ram c -> prefix_delivered write l ram c.
Proof.
  intros W C. destruct (prefix_request _ _ _ C) as (Exist&All).
  split;[exact Exist|]. intros rs Run.
  destruct (All _ Run) as (Args&Bytes&LR&SP).
  destruct C as (R&E&P&_).
  assert (L:register_lookup R30 rs = resume_pc false).
  { apply stdpp.bitvector.definitions.bv_eq. rewrite word_unsigned in LR. exact LR. }
  assert (Len:(List.length (requested_bytes ram rs) <= 64)%nat).
  { rewrite Bytes. cbv. lia. }
  pose proof (complete_write false write ram c rs W R P E Run L Len) as K.
  rewrite Bytes in K. destruct K as (A&B). split;[exact A|].
  intros last out n chunk H. destruct (B last out n chunk H) as (Back&Mem&Count&Data).
  split;[exact Back|]. split;[exact Mem|]. split;[exact Count|]. split;[exact Data|].
  destruct Back as (_&_&PC&_&Stack). split;[now rewrite Stack|].
  unfold fetched. rewrite PC. vm_compute. reflexivity.
Qed.

Definition through_delivery write l ram rs s m :=
  let t := mark_pair 616 rs in
  through_request l ram rs s m /\
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
    forall last, finish_report z last ->
    forall next, error_branch last next ->
    forall c, first_console next c -> prefix_delivered write l after c.

Theorem sample_delivery x y ram write :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram -> full_write write ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_delivery write l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial W l path. destruct (sample_request x y ram X Y O Initial) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z last End next N c K.
  exact (deliver_prefix write l after c W (proj2 (proj2 (proj1 C) target U z Z last End next N) c K)).
Qed.
Print Assumptions deliver_prefix.
Print Assumptions sample_delivery.
