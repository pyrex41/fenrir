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

Definition output_from write l after last :=
  ram_report write l after (uint (register_lookup _PC last)) (uint (register_lookup R1 last)) =
  Some (resume l,stack l,1,cons prefix (cons site nil),uint (register_lookup R0 last)).

Definition through_output write l ram rs s m :=
  let t := mark_pair 616 rs in
  through_report l ram rs s m /\
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    strings after /\
    forall z, returns_to_load target z ->
      forall last, finish_report z last -> output_from write l after last.

Theorem sample_output x y ram write :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram -> full_write write ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_output write l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial W l path. destruct (sample_report x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  destruct (two_views x y) as (L&_). fold l in L.
  destruct (candidate_entry l _ _ X Y O) as (Entry&V&_).
  destruct (proj2 (generic_report _ Entry V) rs T) as (_&_&_&_&Code&_).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after.
  destruct (proj2 (proj1 (proj1 C)) target U) as (_&_&_&Cell&Other&_).
  pose proof (preserve_strings _ _ _ _ after L Initial Other) as Kept.
  split;[exact Kept|]. intros z Z last End.
  destruct (proj2 (proj2 C target U z Z) last End) as (PC&_&Flag&_&Msg).
  unfold output_from. rewrite PC,Flag,Code,Msg.
  exact (ram_report_exact write l after W Kept Cell).
Qed.
Print Assumptions sample_output.
