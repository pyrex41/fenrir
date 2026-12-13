(* The arithmetic lemma and the application proof are rechecked with all
   driver definitions in the store. Both sides see the same captured call. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application.
Open Scope Z_scope.

Theorem agreement P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b n v status chunks cell,
    represents a x /\ represents b y /\
    krun P W respond tick n (first a b) w = VDone [] (Normal v) /\
    application write l flags scratch old = Some (0x1000f0, stack l, status, chunks, cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ cell = message) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\
       observe v = Some (expected (outcome_ok str) "value")) /\
      status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (application_result P W respond tick w x y write l flags scratch old S X Y L F)
    as (a&b&k&r&status&chunks&cell&A&B&_&App&R).
  destruct (driver_run P W respond tick w a b x y S A B)
    as (n&v&obs&Run&Obs&V).
  exists a,b,n,v,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Run|]. split; [exact App|].
  destruct V as [[InRange [str [Rep ->]]]|[Out ->]].
  - destruct R as [[False _]|[_ [_ Yes]]]; [contradiction|].
    right. split; [exact InRange|]. split; [now exists str|exact Yes].
  - destruct R as [[_ [_ No]]|[False _]]; [|contradiction].
    left. split; [exact Out|]. split; [exact Obs|exact No].
Qed.
Print Assumptions agreement.
