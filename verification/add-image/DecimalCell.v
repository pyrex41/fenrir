Require Import armv9_types Segment DecimalDispatch DecimalOutcome DecimalGraduation.
Require Import Link CheckedAdd AddFlag DecimalImage DecimalCall Run DecimalLoaded
  DecimalRequest DecimalApplication DecimalSourceData DecimalSource DecimalProgram
  DecimalExit DecimalDigits DecimalWrapper DecimalProcess.
Open Scope Z_scope.

Require Import DecimalFromReturn FrameBytes.

Theorem decimal_cell_agreement P W respond tick (w:W) x y rs (initial ram:memory) :
  stack_limit P = None -> I64 x -> I64 y -> returned_pair x y rs ram ->
  (I64 (x+y) -> ram = initial) ->
  code app 57 = Some wrapper /\ code entry 14 = Some body /\
  code setter 3 = Some helper /\
  recognize source_bytes = Some (t "3",t "7") /\
  (exists l, valid l x y) /\ (exists write, full_write write) /\
  forall l write flags scratch, valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    load 8 ram slot = cell /\
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    application write l flags scratch (load 8 initial slot) =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    progresses regstate (cons dispatch nil) (returned_outcome write x y ram status chunks) rs /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
      observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\ cell = load 8 initial slot)).
Proof.
  intros S X Y Returned Same.
  destruct (decimal_process_from_return P W respond tick w x y rs ram S X Y Returned)
    as (AppCode&Body&Helper&Recognized&Launch&Host&All).
  split;[exact AppCode|]. split;[exact Body|]. split;[exact Helper|].
  split;[exact Recognized|]. split;[exact Launch|]. split;[exact Host|].
  intros l write flags scratch L F.
  destruct (All l write flags scratch (load 8 initial slot) L F)
    as (a&b&c&n&v&level&status&chunks&cell&Facts).
  exists a,b,c,n,v,level,status,chunks,cell. split;[|exact Facts].
  destruct Facts as (_&_&_&_&_&_&_&_&Verdict).
  destruct Verdict as [(Bad&_&_&_&_&Cell)|(Good&_&_&_&Cell)].
  - destruct Returned as (_&_&_&_&_&_&Result).
    rewrite (proj2 (proj1 (flag_correct x y X Y)) Bad) in Result.
    rewrite Cell. exact (proj2 Result).
  - now rewrite (Same Good),Cell.
Qed.
Print Assumptions decimal_cell_agreement.
