(* Local process theorem. The loader and call are byte-bound. The launch,
   parser, formatter and write ABI still require architectural refinement. *)
Require Import Link CheckedAdd AddFlag DecimalImage DecimalCall Run DecimalLoaded
  DecimalRequest DecimalApplication DecimalSourceData DecimalSource DecimalProgram
  DecimalExit DecimalDigits DecimalWrapper DecimalProcess.
Open Scope Z_scope.

Definition diagnostic : list Z :=
  (map Z.of_N (t "trap: Overflow") ++ [10] ++
   map Z.of_N (t "trap at: verification/add-image/pair.fen:3:10") ++ [10])%list.

Theorem decimal_local_process P W respond tick (w:W) x y :
  stack_limit P = None -> I64 x -> I64 y ->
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
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ List.concat chunks = diagnostic /\
      cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
      observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [decimal_output (x+y)] /\ cell = old)).
Proof.
  intros S X Y.
  split; [exact (proj1 decimal_wrapper_loaded)|].
  split; [exact (proj1 linked_memory)|].
  split; [exact (proj1 (proj2 linked_memory))|].
  split; [exact (proj1 exact_source)|].
  split; [apply launch_exists|]. split; [exact host_exists|].
  intros l write flags scratch old L F.
  destruct (quiet_process P W respond tick w x y l write flags scratch old S X Y L F)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&R&Args&App&Exit&Verdict).
  exists a,b,c,n,v,level,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|].
  split; [exact R|]. split; [exact Args|]. split; [exact App|]. split; [exact Exit|].
  destruct Verdict as [(Out&Obs&Status&Chunks&Cell)|Good].
  - left. split; [exact Out|]. split; [exact Obs|]. split; [exact Status|].
    split; [exact Chunks|]. split; [rewrite Chunks; reflexivity|exact Cell].
  - right. exact Good.
Qed.
Print Assumptions decimal_local_process.

(* Compare the call interpreter's instruction at each visited PC to the
   executable bytes, including the helper reached on overflow. *)
Definition matches_fetch p :=
  exists w, read_at 5 p 4 = Some w /\
            decode p w = instruction p /\ instruction p <> Illegal.

Theorem paths_loaded :
  entry + 4 * Z.of_nat (List.length body) <= setter /\
  Forall matches_fetch ok_path /\ Forall matches_fetch trap_path.
Proof.
  split; [vm_compute; discriminate|].
  split; repeat (apply Forall_cons; [unfold matches_fetch; eexists;
    split; [vm_compute; reflexivity|split; [reflexivity|discriminate]]|]);
    apply Forall_nil.
Qed.
Print Assumptions paths_loaded.
