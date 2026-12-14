(* First composition step for the checked-addition graduation theorem. *)
Require Import Process LaunchBridge SourceBridge.
Open Scope Z_scope.
Theorem graduation_process
    P W respond tick (w:W) x y flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  exists l write,
    valid l x y /\ full_write write /\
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
  destruct (launch_exists x y) as (l & L).
  destruct host_exists as (write & W).
  destruct (quiet_process P W respond tick w x y l write 0 0 0
              Profile X Y L W)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&Init&Run&Args&App&Exit&Result).
  exists l,write. split; [exact L|]. split; [exact W|].
  exists a,b,c,n,v,level,status,chunks,cell.
  repeat split; try assumption.
  exact (proj1 source_artifact_exact).
Qed.
Print Assumptions graduation_process.

