(* The local source interpreter and the prepared wrapper execution use
   the same inputs, console, output chunks and status. *)
Require Import Link CheckedAdd AddFlag DecimalImage DecimalCall Run DecimalLoaded
  DecimalRequest DecimalApplication DecimalSourceData DecimalSource DecimalProgram
  DecimalExit DecimalDigits DecimalWrapper DecimalProcess DecimalGraduation.
Require Import WrapperSeed DecimalPrepared DecimalPaths.
Require FrameBytes EntryMemory.
Open Scope Z_scope.

Theorem decimal_source_paths P W respond tick (w:W) x y :
  stack_limit P = None -> I64 x -> I64 y ->
  code app 57 = Some wrapper /\ code entry 14 = Some body /\
  code setter 3 = Some helper /\
  recognize source_bytes = Some (t "3",t "7") /\
  valid (decimal_layout x y) x y /\ (exists write, full_write write) /\
  decimal_prepared x y (prepared_ram x y) wrapper_registers /\
  forall write flags scratch, full_write write ->
  let ram := prepared_ram x y in
  let l := decimal_layout x y in
  let old := FrameBytes.load 8 (EntryMemory.link_ram ram) slot in
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    application write l flags scratch old =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    observed_wrapper write x y ram status chunks wrapper_registers /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
      observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\ cell = old)).
Proof.
  intros S X Y.
  destruct (decimal_local_process P W respond tick w x y S X Y)
    as (AppCode&Body&Helper&Recognized&_&Host&All).
  pose proof (decimal_layout_valid x y) as L.
  pose proof (prepared_pair x y X Y) as Ready.
  split;[exact AppCode|]. split;[exact Body|]. split;[exact Helper|].
  split;[exact Recognized|]. split;[exact L|]. split;[exact Host|].
  split;[exact Ready|]. intros write flags scratch F ram l old.
  destruct (All l write flags scratch old L F)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&R&Args&App&Exit&Verdict).
  exists a,b,c,n,v,level,status,chunks,cell.
  split;[exact A|]. split;[exact B|]. split;[exact Init|].
  split;[exact R|]. split;[exact Args|]. split;[exact App|]. split;[exact Exit|].
  split;[|exact Verdict].
  apply wrapper_observation;[exact X|exact Y|exact F|exact Ready|].
  destruct Verdict as [(Bad&_&Status&Chunks&_)|(Good&_&Status&Chunks&_)].
  - left. exact (conj Bad (conj Status Chunks)).
  - right. exact (conj Good (conj Status Chunks)).
Qed.
Print Assumptions decimal_source_paths.
