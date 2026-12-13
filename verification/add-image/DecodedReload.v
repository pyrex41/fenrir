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

Definition restored_state z :=
  popped (clear_guard (clear_guard (mark_pair 609 z))) saved_code saved_link.

Definition reload_result z ram s m :=
  s = mark_pair 609 z /\ exists d, plain_gpr MemOp_LOAD d /\ m = load_rest s d /\
  reload ram d (restored_state z) tt s m
    (List.app (pair_reads (sp s) saved_code saved_link) restored_registers).

Definition through_reload l ram t s m :=
  through_helper l ram t s m /\
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
      stage (reload_result z after) (reset z)
        (__DecodeA64 (uint (register_lookup _PC z)) (at_body 12)) (cons (Name SEE) nil) /\
      sp (restored_state z) = frame l /\
      register_lookup R1 (restored_state z) = saved_code /\
      register_lookup R30 (restored_state z) = saved_link.

Theorem decoded_reload x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_reload l ram (mark_pair 616 rs)) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (sample_helper x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  destruct (two_views x y) as (L&_). fold l in L.
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z.
  destruct (proj2 C target U) as (_&Lo&Hi&_&_&_&K).
  destruct (K z Z) as (R&_&P&_).
  destruct (reload_entry _ _ _ _ L R P) as (Decode&Ready&SP).
  split.
  - eapply refine_stage;[exact Decode|]. intros r rest (->&d&D&->).
    split;[reflexivity|]. exists d. split;[exact D|]. split;[reflexivity|].
    exact (sample_reload x y _ after _ Ready SP D Lo Hi).
  - destruct (pointers _ _ _ L) as (_&_&_&_&Back).
    unfold restored_state,popped,sp,clear_guard. simplify_regs.
    unfold sp in SP. rewrite SP,Back. now repeat split.
Qed.
Print Assumptions decoded_reload.
