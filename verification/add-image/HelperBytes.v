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
Definition through_helper l ram t s m :=
  through_site l ram t s m /\
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    after = updated (fun q => q) l ram /\
    load 8 after (spill l) = 1 /\ load 8 after (spill l+8) = caller /\
    load 8 after Image.slot = Image.message /\
    (forall q, (q < spill l \/ spill l + 16 <= q) ->
      (q < Image.slot \/ Image.slot + 8 <= q) -> after q = ram q) /\
    (exists z, returns_to_load target z) /\
    forall z, returns_to_load target z ->
      ready_at z /\ fetched z (at_body 12) /\ sp z = down (frame l) /\
      register_lookup _PC z = Ox"0000000000102B00" /\ register_lookup __ThisInstrEnc z = __A64.

Theorem sample_helper x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_helper l ram (mark_pair 616 rs)) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (sample_site_execution x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&Stage).
  destruct (two_views x y) as (L&Map&_). fold l in L,Map.
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&_).
  destruct (generic_report _ H V) as (_&K).
  destruct (K _ T) as (PC&E&_&Enc&One&Link).
  set (t:=mark_pair 616 rs).
  split;[exact F|]. eapply refine_stage;[exact Stage|]. intros s m C.
  split;[exact C|]. intros target U after.
  assert (Bytes:after = updated (fun q => q) l ram).
  { unfold after,t. rewrite (proj2 (proj2 C target U)).
    destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
    unfold saved_ram. rewrite mark_sp,E,S. unfold low_at,high_at.
    rewrite !word_unsigned,Lo,Hi. unfold mark_pair,reset. simplify_regs.
    rewrite One,Link. reflexivity. }
  rewrite Bytes. split;[reflexivity|].
  destruct (restored_words _ _ _ _ ram L Map) as (Lo&Hi&Msg&Other).
  split;[exact Lo|]. split;[exact Hi|]. split;[exact Msg|]. split;[exact Other|].
  replace (frame l) with (sp t) by (unfold t; rewrite mark_sp,E,S; reflexivity).
  apply after_helper;[exact (before_location _ _ _ _ L X Y O T)| | |exact U];
    unfold t,mark_pair,reset; simplify_regs; assumption.
Qed.
Print Assumptions sample_helper.
