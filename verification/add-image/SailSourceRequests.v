(* Compiler correctness for the fixed checked-add program. Join the
   Búri observation to all three separate decoder prefixes. The local
   launch witness supplies no evidence of actual boot or memory replies. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Program Exit Process FrameBytes.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 SailNext SailJoin SailInvoke SailOverflow
  SailExclusive SailProgram SailPair SailReporter SailStackPath SailAccess.
Import Defs.
Open Scope Z.
Require Import SailInputs SailGpr SailThree.

Definition requests l x y :=
  let path := overflow_prefix (idle (begin_call l x y)) in
  (exists rs,path rs) /\
  forall rs,path rs -> descriptors rs /\ three_requests l rs.

Theorem local_launch x y :
  I64 x -> I64 y ->
  exists l write, valid l x y /\ full_write write /\
    ready l x y (if overflow_bit x y then 1 else 0) /\
    (~ I64 (x+y) -> requests l x y).
Proof.
  intros X Y. destruct (launch_exists x y) as (l&L).
  destruct host_exists as (write&F).
  exists l,write. split; [exact L|]. split; [exact F|].
  split; [exact (idle_call _ _ _ L X Y)|].
  intro B. apply reporter_requests;try assumption.
  exact (proj2 (proj1 (flag_correct _ _ X Y)) B).
Qed.
Theorem source_and_requests P W respond tick (w:W) x y l write flags scratch (m:memory) :
  stack_limit P = None -> I64 x -> I64 y -> valid l x y -> full_write write ->
  exists a b c n v status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    call_input l = Some (begin_call l x y) /\
    refines_call l x y m status cell /\ ready l x y status /\
    application write l flags scratch (load 8 m slot) = Some (0x1000f0,stack l,status,chunks,cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message /\ requests l x y) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = load 8 m slot)).
Proof.
  intros S X Y L F.
  destruct (source_and_access P W respond tick w x y l write flags scratch m S X Y L F)
    as (a&b&c&n&v&rc&out&cell&A&B&Init&Eval&Place&Call&Ready&App&Verdict).
  exists a,b,c,n,v,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|]. split; [exact Eval|].
  split; [exact Place|]. split; [exact Call|]. split; [exact Ready|]. split; [exact App|].
  destruct Verdict as [(Bad&Obs&Code&Chunks&Cell)|Good]; [left|now right].
  split; [exact Bad|]. split; [exact Obs|]. split; [exact Code|].
  split; [exact Chunks|]. split; [exact Cell|].
  apply reporter_requests;try assumption. exact (proj2 (proj1 (flag_correct _ _ X Y)) Bad).
Qed.
Print Assumptions local_launch.
Print Assumptions source_and_requests.
