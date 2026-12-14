(* Conditional agreement at the wrapper return boundary. The source
   interpreter, local application and both Sail continuations share one
   pair of observations. Reachability of returned_pair remains separate. *)
Require Import armv9_types Segment DecimalDispatch DecimalOutcome DecimalGraduation.
Require Import Link CheckedAdd AddFlag DecimalImage DecimalCall Run DecimalLoaded
  DecimalRequest DecimalApplication DecimalSourceData DecimalSource DecimalProgram
  DecimalExit DecimalDigits DecimalWrapper DecimalProcess.
Open Scope Z_scope.

Theorem decimal_process_from_return P W respond tick (w:W) x y rs ram :
  stack_limit P = None -> I64 x -> I64 y -> returned_pair x y rs ram ->
  code app 57 = Some wrapper /\ code entry 14 = Some body /\
  code setter 3 = Some helper /\
  recognize source_bytes = Some (t "3",t "7") /\
  (exists l, valid l x y) /\ (exists write, full_write write) /\
  forall l write flags scratch old, valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    application write l flags scratch old =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    progresses regstate (cons dispatch nil) (returned_outcome write x y ram status chunks) rs /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
      observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\ cell = old)).
Proof.
  intros S X Y Returned.
  destruct (decimal_local_process P W respond tick w x y S X Y)
    as (AppCode&Body&Helper&Recognized&Launch&Host&All).
  split;[exact AppCode|]. split;[exact Body|]. split;[exact Helper|].
  split;[exact Recognized|]. split;[exact Launch|]. split;[exact Host|].
  intros l write flags scratch old L F.
  destruct (All l write flags scratch old L F)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&R&Args&App&Exit&Verdict).
  exists a,b,c,n,v,level,status,chunks,cell.
  split;[exact A|]. split;[exact B|]. split;[exact Init|].
  split;[exact R|]. split;[exact Args|]. split;[exact App|]. split;[exact Exit|].
  split;[|exact Verdict].
  pose proof (decimal_returned_pair write x y rs ram X Y F Returned) as Run.
  pose proof (proj1 (flag_correct x y X Y)) as Flag.
  destruct Verdict as [(Bad&_&Status&Chunks&_)|(Good&_&Status&Chunks&_)].
  - rewrite (proj2 Flag Bad) in Run. now rewrite Status,Chunks.
  - assert (Ok:overflow_bit x y = false).
    { destruct (overflow_bit x y) eqn:O;[exfalso;apply (proj1 (proj1 (flag_correct _ _ X Y)) O);exact Good|reflexivity]. }
    rewrite Ok in Run. now rewrite Status,Chunks.
Qed.
Print Assumptions decimal_process_from_return.
