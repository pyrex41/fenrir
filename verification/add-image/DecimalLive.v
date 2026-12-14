(* The heap can change memory after publication. Only the five read
   ranges must survive. The pre-call diagnostic cell can be arbitrary. *)
Require Import Link CheckedAdd AddFlag DecimalSourceData DecimalProgram
  DecimalImage DecimalApplication DecimalLoaded DecimalDigits DecimalGraduation
  DecimalMatchedPaths DecimalClassified DecimalFinalFrame DecimalPrepared
  DecimalCaptured DecimalFinite DecimalProgress DecimalExecution
  DecimalBootMove DecimalBootJoin DecimalRuntimeFrame DecimalHeapStack DecimalHeapBoundary Run.
Require DecimalQuietCopy DecimalOptionRun DecimalQuietSetter DecimalOptionRam.
Open Scope Z_scope.

Theorem captured_live P W respond tick (w:W) x y :
  stack_limit P = None -> I64 x -> I64 y ->
  (exists write, full_write write) /\
  (exists before, heap_return before) /\
  forall a0 b0 r,
  let m := DecimalQuietCopy.copy_quiet (DecimalQuietCopy.option_ram x y) in
  let handler := DecimalOptionRun.match_and_set a0 b0 r m in
  (exists s, handler = Some s) /\
  forall s, handler = Some s ->
  let ram := DecimalOptionRam.publish_input (DecimalQuietSetter.contents s) in
  (forall start size, runtime_frame ram (heap_fields ram start size)) /\
  (forall fp work start size, 0 <= fp < 2^64 -> 0 <= work < 2^64 ->
    let out := heap_fields (heap_saved ram fp 0x1000e8 work 0x108000) start size in
    runtime_frame ram out /\ heap_slots out fp 0x1000e8 work 0x108000) /\
  forall write, full_write write ->
  exists a b c n v status chunks,
    represents a x /\ represents b y /\
    readback a b = Some c /\ from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    (forall live, runtime_frame ram live ->
      heap_continuation (fun before live =>
      (exists initial, decimal_boot_move_instr before initial) /\
      forall initial, decimal_boot_move_instr before initial ->
        finite_digits initial live /\ prefix_progress write initial live /\
        wrapper_result write initial live status chunks 0
          (if overflow_bit x y then message else FrameBytes.load 8 live slot)) live) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic) \/
     (I64 (x+y) /\ (exists z, represents z (x+y) /\
       observe v = Some (expected (outcome_ok z) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)])).
Proof.
  intros S X Y.
  destruct (matched_source_paths P W respond tick w x y S X Y)
    as (_&_&_&_&_&Host&All).
  split;[exact Host|]. split;[exact heap_return_inhabited|].
  intros a0 b0 r m handler. destruct (All a0 b0 r) as (Run&After).
  split;[exact Run|]. intros s H ram.
  split;[exact (heap_fields_frame ram)|].
  split;[exact (heap_memory_result ram)|]. intros write Full.
  destruct (After s H) as (_&Exec).
  destruct (Exec write false 0 Full)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&From&K&_&_&_&_&_&_&Status&Chunks&_&_&_&_&Verdict).
  exists a,b,c,n,v,status,chunks.
  split;[exact A|]. split;[exact B|]. split;[now rewrite readback_source|].
  split;[exact From|]. split;[exact K|]. split.
  - intros live Frame. apply extend_return. intros before Heap.
    destruct (heap_to_live_wrapper x y a0 b0 r s before live X Y H Frame Heap)
      as (Start&Each).
    split;[exact Start|]. intros initial Step. pose proof (Each initial Step) as Ready.
    split;[exact (wrapper_finite_digits x y live write X Y Full Ready)|].
    split;[exact (parser_progress x y live write X Y Full Ready)|].
    pose proof (execution_result x y live write X Y Full Ready) as Result.
    rewrite dispatch_level,(proj2 (classified_paths x y live initial write X Y Full Ready)) in Result.
    destruct Ready as (_&_&_&Level&_). rewrite Level in Result.
    rewrite Status,Chunks. exact Result.
  - destruct Verdict as [(Bad&O&T&C&D&_)|(Good&O&T&C&_)].
    + left. exact (conj Bad (conj O (conj T (conj C D)))).
    + right. exact (conj Good (conj O (conj T C))).
Qed.
Print Assumptions captured_live.
