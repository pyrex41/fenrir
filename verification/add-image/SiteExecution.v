(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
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
Definition through_site l ram t s m :=
  let bytes := saved_ram (fun q => q) t ram in
  save_to_site l ram t s m /\
  forall target, materialize (after_save t) target ->
    stage (site_result l bytes (site_mark target)) (reset target)
      (__DecodeA64 (uint (register_lookup _PC target)) (at_setter 1)) (cons (Name SEE) nil) /\
    write_site bytes (site_mark target) = store 8 bytes Image.slot Image.message.

Theorem sample_site_execution x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_site l ram (mark_pair 616 rs)) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (sample_to_site x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&S).
  destruct (two_views x y) as (L&_). fold l in L.
  pose proof (ready_after _ (before_location _ _ _ _ L X Y O T)) as R.
  destruct (candidate_entry l _ _ X Y O) as (H&V&_).
  destruct (generic_report _ H V) as (_&K).
  destruct (K _ T) as (PC&_&_&E&_).
  set (t:=mark_pair 616 rs).
  assert (P:register_lookup _PC (after_save t) = Ox"0000000000102AF4").
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs. rewrite PC. reflexivity. }
  assert (Enc:register_lookup __ThisInstrEnc (after_save t) = __A64).
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs. exact E. }
  split;[exact F|]. eapply refine_stage;[exact S|]. intros s m C.
  split;[exact C|]. intros target U.
  destruct C as (_&_&N). destruct (N target U) as ((Node&Msg&Slot&_)&Write).
  split.
  - apply store_location;[|exact Slot|exact Msg].
    rewrite (proj1 (materialize_iff _ _ (proj1 (proj1 R)) P Enc) U).
    apply ready_location. exact R.
  - unfold write_site,site_mark,reset. simplify_regs. exact Write.
Qed.
Print Assumptions sample_site_execution.
