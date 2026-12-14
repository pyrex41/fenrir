Require Import Link CheckedAdd AddFlag armv9_types Segment SegmentBind WrapperSeed
  QuietMemory EntryMemory DecimalStartup DecimalPrepared DecimalStrings DecimalLinkStrings
  DecimalParsed DecimalEndPath DecimalCallEntry DecimalBodyInvoke DecimalRestore
  DecimalDispatch DecimalOutcome DecimalToReporter DecimalDigits DecimalReporterEnd.
Require DecimalApplication DecimalLoaded.
Open Scope Z_scope.
Require Import DecimalClassified DecimalMustStartup DecimalMustReporter
  DecimalPaths DecimalHelperReturn SailStage SailOpening SailGuarded SiteWalk SailRetry SailStackRequests SailWordStep.

(* Make the memory used by dispatch explicit at both branches. *)
Definition ram_call write x y ram status chunks rs :=
  let out := dispatch_memory x y ram in
  let finish := returned_outcome write x y out status chunks in
  (I64 (x+y) /\ out = link_ram ram /\
    progresses regstate (List.app call_steps (cons normal_path (cons dispatch nil)))
      finish rs) \/
  (~ I64 (x+y) /\ out = reporter_bytes (SailBoundaries.sample_layout x y) (link_ram ram) /\
    progresses regstate (List.app call_steps (cons overflow_prefix nil))
      (fun t => report_start t /\ must_report x y (link_ram ram) t (fun last actual =>
        actual = out /\ returned_pair x y last actual /\
        progresses regstate (cons dispatch nil) finish last)) rs).

Lemma ram_call_lift write x y ram status chunks rs :
  I64 x -> I64 y ->
  observed_call write x y (link_ram ram) status chunks rs ->
  ram_call write x y ram status chunks rs.
Proof.
  intros X Y [(Good&_&_&Run)|(Bad&_&_&Run)];unfold ram_call,dispatch_memory.
  - destruct (overflow_bit x y) eqn:F.
    + exfalso. exact (proj1 (proj1 (flag_correct x y X Y)) F Good).
    + left. exact (conj Good (conj eq_refl Run)).
  - rewrite (proj2 (proj1 (flag_correct x y X Y)) Bad).
    right. split;[exact Bad|]. split;[reflexivity|].
    eapply segment_map;[exact Run|]. intros t (Start&End).
    split;[exact Start|]. apply reporter_must.
    unfold reporter_end in *. eapply refine_stage;[exact End|].
    intros s m (Thru&K). split;[exact Thru|]. intros target T z Z.
    destruct (K target T z Z) as (Next&All).
    split;[exact Next|]. intros last L. exact (conj eq_refl (All last L)).
Qed.

Theorem wrapper_ram_paths write x y ram status chunks rs :
  I64 x -> I64 y -> observed_wrapper write x y ram status chunks rs ->
  must_startup ram (progresses regstate (parse_checked (link_ram ram))
    (ram_call write x y ram status chunks)) rs.
Proof.
  intros X Y (_&Call&All). apply (startup_must x y).
  split;[exact Call|]. intros t T. destruct (All t T) as (Entry&Clear&Save).
  split;[exact Entry|]. split;[exact Clear|]. intros z Z.
  eapply refine_stage;[exact (Save z Z)|]. intros s m (Stored&Next&Read).
  split;[exact Stored|]. split;[exact Next|]. intros u U.
  destruct (Read u U) as (Begin&Load).
  split;[exact Begin|]. intros v V.
  eapply refine_stage;[exact (Load v V)|]. intros r rest (Loaded&Advance&K).
  split;[exact Loaded|]. split;[exact Advance|]. intros q Q.
  eapply segment_map;[exact (K q Q)|]. intros start R.
  exact (ram_call_lift write x y ram status chunks start X Y R).
Qed.
Print Assumptions wrapper_ram_paths.
