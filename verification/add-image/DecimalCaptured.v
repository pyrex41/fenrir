(* The input state and function store are rendered independently from
   initial.json and store.fkl. Only the named operands remain variable. *)
Require Import Link CheckedAdd DecimalSourceData DecimalSource DecimalProgram
  CaptureWire LivePacket LiveInitial DecimalImage DecimalApplication DecimalLoaded
  DecimalDigits DecimalGraduation DecimalPrepared WrapperSeed DecimalMatchedPaths
  DecimalExecution DecimalProgress DecimalFinite DecimalBootMove DecimalBootJoin Run.
Require DecimalQuietCopy DecimalOptionRun DecimalQuietSetter DecimalOptionRam.
Open Scope Z_scope.

Definition readback a b :=
  match restore_capture live with
  | Some st => Some (Cfg (Ret (VPartial (t "dm.run") []))
      [KApply [live_initial a b;values [VSym (t "replies")];int 128]] st)
  | None => None
  end.

Lemma readback_source a b : readback a b = from_source source_bytes a b.
Proof.
  unfold readback,from_source. rewrite live_restored,live_initial_exact.
  destruct DecimalSource.exact_source as (R&_&_&_&_&_&Init).
  rewrite R,Init. reflexivity.
Qed.
Print Assumptions readback_source.

Theorem captured_wrapper P W respond tick (w:W) x y :
  stack_limit P = None -> I64 x -> I64 y ->
  (exists write, full_write write) /\
  forall a0 b0 r,
  let m := DecimalQuietCopy.copy_quiet (DecimalQuietCopy.option_ram x y) in
  let handler := DecimalOptionRun.match_and_set a0 b0 r m in
  (exists s, handler = Some s) /\
  forall s, handler = Some s ->
  let ram := DecimalOptionRam.publish_input (DecimalQuietSetter.contents s) in
  decimal_prepared x y ram wrapper_registers /\
  (exists before, heap_return before) /\
  (forall before, heap_return before ->
    (exists initial, decimal_boot_move_instr before initial) /\
    forall initial, decimal_boot_move_instr before initial ->
      decimal_prepared x y ram initial) /\
  forall write, full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    readback a b = Some c /\ from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    (forall initial, decimal_prepared x y ram initial ->
      finite_digits initial ram /\
      prefix_progress write initial ram /\
      wrapper_result write initial ram status chunks level cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists z, represents z (x+y) /\
       observe v = Some (expected (outcome_ok z) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\
      cell = FrameBytes.load 8 ram slot)).
Proof.
  intros S X Y.
  destruct (matched_source_paths P W respond tick w x y S X Y)
    as (_&_&_&_&_&Host&All).
  split;[exact Host|]. intros a0 b0 r m handler.
  destruct (All a0 b0 r) as (Run&After).
  split;[exact Run|]. intros s H ram.
  destruct (After s H) as (Ready&Exec). split;[exact Ready|].
  split;[exact heap_return_inhabited|].
  split;[intros before Heap;exact (heap_to_wrapper x y a0 b0 r s before X Y H Heap)|].
  intros write Full.
  destruct (Exec write false 0 Full)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&From&K&_&_&_&_&_&_&_&_&_&Each&_&_&Verdict).
  exists a,b,c,n,v,level,status,chunks,cell.
  split;[exact A|]. split;[exact B|]. split;[now rewrite readback_source|].
  split;[exact From|]. split;[exact K|]. split;[|exact Verdict].
  intros initial Prepared. split.
  - exact (wrapper_finite_digits x y ram write X Y Full Prepared).
  - exact (Each initial Prepared).
Qed.
Print Assumptions captured_wrapper.
