(* First composition step for the checked-addition graduation theorem. *)
Require Import SailBoundaries StartupBind WrapperRam WrapperSeed WrapperPair.
Require Import Link CheckedAdd AddFlag Image Call Run Loaded Request Application
  SourceData Source Program Exit Process.
Open Scope Z_scope.
Theorem graduation_process
    P W respond tick (w:W) x y flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  let l := sample_layout x y in
  valid l x y /\ (exists host, full_write host) /\
  forall write, full_write write ->
    wrapper_continues (checked_command_result write x y) x y
      (wrapper_ram x y) wrapper_registers /\
    exists a b c n v level status chunks cell,
      represents a x /\ represents b y /\
      recognize source_bytes = Some (t "3",t "7") /\
      from_source source_bytes a b = Some c /\
      krun P W respond tick n c w = VDone [] (Normal v) /\
      parse_quiet (arguments x y) = Some (level,input l) /\
      application write l flags scratch old =
        Some (0x1000f0, stack l, status, chunks, cell) /\
      exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
      ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
        status = 1 /\ chunks = [prefix;site] /\ cell = message) \/
       (I64 (x+y) /\ (exists s, represents s (x+y) /\
         observe v = Some (expected (outcome_ok s) "value")) /\
        status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros Profile X Y.
  intro l. assert (L : valid l x y) by exact (proj1 (two_views x y)).
  split; [exact L|]. split; [exact host_exists|].
  intros write Full. split; [exact (wrapper_pair write x y Full X Y)|].
  destruct (quiet_process P W respond tick w x y l write flags scratch old
              Profile X Y L Full)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&Run&Args&App&Exit&Result).
  exists a,b,c,n,v,level,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split; [exact (proj1 exact_source)|].
  split; [exact Init|]. split; [exact Run|]. split; [exact Args|].
  split; [exact App|]. split; [exact Exit|]. exact Result.
Qed.
Print Assumptions graduation_process.
