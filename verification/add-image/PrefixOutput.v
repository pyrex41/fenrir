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
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Definition buffer_at (ram:memory) rs :=
  DiagnosticBytes.bytes ram (uint (register_lookup R0 rs))
    (Z.to_nat (uint (register_lookup R1 rs))).

Definition prefix_ready l ram rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  uint (register_lookup _PC rs) = Loaded.console /\
  uint (register_lookup R30 rs) = Application.addr 38 /\
  sp rs = frame l /\
  uint (register_lookup R0 rs) = Loaded.app + 196 /\
  uint (register_lookup R1 rs) = 15 /\ buffer_at ram rs = Loaded.prefix.

Lemma console_arguments l ram rs :
  strings ram -> ready_at rs -> register_lookup _PC rs = Ox"0000000000102A84" ->
  register_lookup __ThisInstrEnc rs = __A64 -> sp rs = frame l ->
  (exists s, first_console rs s) /\
  forall s, first_console rs s -> prefix_ready l ram s.
Proof.
  intros M R P E S.
  assert (K:forall s, first_console rs s <-> s = console_entry rs)
    by (intro s; exact (first_console_iff _ _ (proj1 (proj1 R)) P E)).
  split;[eexists;apply K;reflexivity|].
  intros s Run. apply K in Run. subst s. split.
  - unfold console_entry,sized,buffer,pc_next,console_state,prefix_reg,marked,reset,clear_branch.
    preserve_ready. exact R.
  - unfold buffer_at,sp. expand_buffer.
    split;[exact E|]. split;[reflexivity|]. split;[reflexivity|]. split;[exact S|].
    split;[reflexivity|]. split;[reflexivity|]. exact (proj1 (diagnostic_buffers _ M)).
Qed.
Print Assumptions console_arguments.

Definition through_prefix l ram rs s m :=
  let t := mark_pair 616 rs in
  through_branch l ram rs s m /\
  forall target, materialize (after_save t) target ->
    let after := write_site (saved_ram (fun q => q) t ram) (site_mark target) in
    forall z, returns_to_load target z ->
    forall last, finish_report z last ->
    forall next, error_branch last next ->
      (exists c, first_console next c) /\
      forall c, first_console next c -> prefix_ready l after c.

Theorem sample_prefix x y ram :
  I64 x -> I64 y -> overflow_bit x y = true -> strings ram ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (through_prefix l ram rs) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O Initial l path. destruct (sample_branch x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&H).
  split;[exact F|]. eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z last End next N.
  destruct (proj2 (proj2 C target U z Z last End) next N) as (Ready&_&PC&Enc&Stack).
  destruct (proj2 (proj1 (proj1 (proj1 C))) target U) as (_&_&_&_&Other&_).
  destruct (two_views x y) as (L&_).
  exact (console_arguments l after next (preserve_strings _ _ _ _ after L Initial Other)
    Ready PC Enc Stack).
Qed.
Print Assumptions sample_prefix.
