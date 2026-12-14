(* Agreement after the modeled quiet option. The wrapper paths are
   classified independently before destructing the application verdict. *)
Require Import Link CheckedAdd AddFlag DecimalImage DecimalCall Run DecimalLoaded
  DecimalRequest DecimalApplication DecimalSourceData DecimalSource DecimalProgram
  DecimalExit DecimalDigits DecimalWrapper DecimalProcess DecimalGraduation.
Require Import WrapperSeed DecimalPrepared DecimalPaths DecimalClassified.
Require Import DecimalFinalFrame DecimalMustStartup DecimalRamPaths DecimalAnsweredCall DecimalExecution DecimalProgress.
Require Segment DecimalEndPath EntryMemory armv9_types.
Require QuietMemory FrameBytes DecimalQuietCopy DecimalQuietSetter DecimalOptionRam DecimalOptionRun.
Open Scope Z_scope.

Theorem matched_source_paths P W respond tick (w:W) x y :
  stack_limit P = None -> I64 x -> I64 y ->
  code app 57 = Some wrapper /\ code entry 14 = Some body /\
  code setter 3 = Some helper /\
  recognize source_bytes = Some (t "3",t "7") /\
  valid (decimal_layout x y) x y /\ (exists write, full_write write) /\
  forall a0 b0 r,
  let m := DecimalQuietCopy.copy_quiet (DecimalQuietCopy.option_ram x y) in
  let handler := DecimalOptionRun.match_and_set a0 b0 r m in
  (exists s, handler = Some s) /\
  forall s, handler = Some s ->
  let ram := DecimalOptionRam.publish_input (DecimalQuietSetter.contents s) in
  decimal_prepared x y ram wrapper_registers /\
  forall write flags scratch, full_write write ->
  let l := decimal_layout x y in
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    application write l flags scratch (FrameBytes.load 8 ram slot) =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    QuietMemory.log_level (dispatch_memory x y ram) = level /\
    observed_wrapper write x y ram status chunks wrapper_registers /\
    must_startup ram
      (Segment.progresses armv9_types.regstate
        (DecimalEndPath.parse_checked (EntryMemory.link_ram ram))
        (ram_call write x y ram status chunks))
      wrapper_registers /\
    status = pair_status x y /\ chunks = pair_chunks x y /\
    wrapper_result write wrapper_registers ram status chunks level cell /\
    (forall initial, decimal_prepared x y ram initial ->
      prefix_progress write initial ram /\
      wrapper_result write initial ram status chunks level cell) /\
    parsed_runs x y ram write wrapper_registers /\
    FrameBytes.load 8 (dispatch_memory x y ram) slot = cell /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists z, represents z (x+y) /\
      observe v = Some (expected (outcome_ok z) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\
      cell = FrameBytes.load 8 ram slot)).
Proof.
  intros S X Y.
  destruct (decimal_local_process P W respond tick w x y S X Y)
    as (AppCode&Body&Helper&Recognized&_&Host&All).
  pose proof (decimal_layout_valid x y) as L.
  split;[exact AppCode|]. split;[exact Body|]. split;[exact Helper|].
  split;[exact Recognized|]. split;[exact L|]. split;[exact Host|].
  intros a0 b0 r m handler.
  destruct (DecimalOptionRun.quiet_to_prepared x y a0 b0 r X Y) as (_&Run&After).
  split;[eexists;exact Run|]. intros s H ram.
  destruct (After s H) as (_&_&Ready).
  split;[exact Ready|]. intros write flags scratch F l.
  destruct (classified_paths x y ram wrapper_registers write X Y F Ready) as (Paths&Slot).
  destruct (All l write flags scratch (FrameBytes.load 8 ram slot) L F)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&R&Args&App&Exit&Verdict).
  exists a,b,c,n,v,level,status,chunks,cell.
  split;[exact A|]. split;[exact B|]. split;[exact Init|].
  split;[exact R|]. split;[exact Args|]. split;[exact App|]. split;[exact Exit|].
  assert (Log:QuietMemory.log_level (dispatch_memory x y ram) = level).
  { rewrite dispatch_level. destruct Ready as (_&_&_&Level&_).
    unfold ram. rewrite Level. rewrite parse_request in Args. now injection Args. }
  split;[exact Log|].
  assert (Sync:status = pair_status x y /\ chunks = pair_chunks x y /\
      FrameBytes.load 8 (dispatch_memory x y ram) slot = cell).
  { rewrite Slot. unfold pair_status,pair_chunks.
    destruct Verdict as [(Bad&_&Status&Chunks&_&Cell)|(Good&_&Status&Chunks&Cell)].
    + rewrite (proj2 (proj1 (flag_correct x y X Y)) Bad). now repeat split.
    + destruct (overflow_bit x y) eqn:Flag.
      * exfalso. exact (proj1 (proj1 (flag_correct x y X Y)) Flag Good).
      * now repeat split. }
  destruct Sync as (Status&Chunks&Cell).
  rewrite <- Status, <- Chunks in Paths.
  split;[exact Paths|]. split;[exact (wrapper_ram_paths write x y ram status chunks wrapper_registers X Y Paths)|].
  split;[exact Status|]. split;[exact Chunks|].
  split.
  { rewrite Status,Chunks,<- Log,<- Cell. exact (execution_result x y ram write X Y F Ready). }
  split.
  { intros initial Prepared. split;[exact (parser_progress x y ram write X Y F Prepared)|].
    rewrite Status,Chunks,<- Log,<- Cell.
    exact (execution_result x y ram write X Y F Prepared). }
  split;[exact (answer_to_call x y ram write X Y F Ready)|].
  exact (conj Cell Verdict).
Qed.
(* Share loading of the retained dependencies across assumption reports. *)
Print Assumptions DecimalAnsweredStartup.prepared_runs.
Print Assumptions answer_to_call.
Print Assumptions execution_result.
Print Assumptions parser_progress.
Print Assumptions matched_source_paths.
