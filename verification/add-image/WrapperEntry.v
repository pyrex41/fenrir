(* Return from the location helper with the actual post-store registers. *)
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

Definition through_branch l ram rs s m :=
  through_report l ram rs s m /\
  forall target, materialize (after_save (mark_pair 616 rs)) target ->
    forall z, returns_to_load target z ->
    forall last, finish_report z last ->
      (exists next, error_branch last next) /\
      forall next, error_branch last next ->
        ready_at next /\ fetched next (wrapper_word 35) /\
        register_lookup _PC next = Ox"0000000000102A84" /\
        register_lookup __ThisInstrEnc next = __A64 /\ sp next = frame l.

Theorem sample_branch x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_branch l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (sample_report x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U z Z last End.
  destruct C as (Reload&Return).
  destruct (proj2 (proj1 Reload) target U) as (_&_&_&_&_&_&K).
  destruct (K z Z) as (R&_&_&P&E).
  destruct (after_report z last R P E End) as (Exist&All).
  split;[exact Exist|]. intros next N.
  destruct (All _ N) as (Ready&Fetch&PC&Enc&Stack).
  destruct (proj2 Reload target U z Z) as (_&Frame&_).
  destruct (proj2 (final_return _ R P E) _ End) as (_&_&_&Back&_).
  rewrite Stack,Back,Frame. split;[exact Ready|]. split;[exact Fetch|]. now auto.
Qed.
Print Assumptions sample_branch.
