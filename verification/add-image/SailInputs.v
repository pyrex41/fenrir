(* Link the compiler's source theorem to the prepared call. The full
   byte-summary return theorem still uses the original call state. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Program Exit Process FrameBytes.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 SailNext SailJoin SailInvoke SailOverflow
  SailExclusive SailProgram SailPair SailReporter SailStackPath SailAccess.
Import Defs.
Open Scope Z.

Definition ready l x y status :=
  let rs := idle (begin_call l x y) in
  entry_state rs /\ sint (register_lookup R1 rs) = x /\
  sint (register_lookup R0 rs) = y /\ sp rs = frame l /\
  (exists last,machine rs status last) /\
  forall rc last, machine rs rc last ->
    rc = status /\
    ((rc = 0 /\ sint (register_lookup R0 last) = x+y /\
       register_lookup R1 last = Ox"0000000000000000" /\
       register_lookup _PC last = Ox"0000000000102A48" /\ sp last = frame l) \/
     (rc = 1 /\ inputs_ok last /\ inputs_ok (reload_state last) /\ five_accesses last)).

Theorem idle_call l x y :
  valid l x y -> I64 x -> I64 y ->
  ready l x y (if overflow_bit x y then 1 else 0).
Proof.
  intros L X Y. unfold ready. cbv zeta.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&A&B&S).
  pose proof (idle_entry _ H) as I.
  pose (rs:=idle (begin_call l x y)).
  assert (P:sint (register_lookup R1 rs) = x /\
    sint (register_lookup R0 rs) = y /\ sp rs = frame l).
  { unfold sp,rs,idle,begin_call. simplify_regs.
    rewrite A,B,S,(embed _ X),(embed _ Y). auto. }
  destruct P as (R1&R0&SP). fold rs.
  split; [exact I|]. split; [exact R1|]. split; [exact R0|]. split; [exact SP|].
  destruct (overflow_bit x y) eqn:F.
  - destruct (prepared _ _ _ L X Y F) as ([t T]&All).
    split; [exists t;right;auto|].
    intros rc last [(->&N)|(->&O)].
    + exfalso. exact (exclusive _ _ _ I N T).
    + split; [reflexivity|]. right. split; [reflexivity|now apply All].
  - assert (N:no_overflow rs) by (unfold no_overflow;now rewrite R1,R0).
    destruct (normal_return rs I N) as ([t T]&All).
    split; [exists t;left;auto|].
    intros rc last [(->&W)|(->&O)].
    + destruct (All _ W) as (PC&Z&_&Ptr&Sum).
      rewrite R1,R0,(proj2 (flag_correct _ _ X Y) F) in Sum.
      split; [reflexivity|]. left. split; [reflexivity|]. split; [exact Sum|].
      split; [exact Z|]. split; [exact PC|]. unfold sp in *. now rewrite Ptr.
    + exfalso. exact (exclusive _ _ _ I T O).
Qed.

Theorem source_and_access P W respond tick (w:W) x y l write flags scratch (m:memory) :
  stack_limit P = None -> I64 x -> I64 y -> valid l x y -> full_write write ->
  exists a b c n v status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    call_input l = Some (begin_call l x y) /\
    refines_call l x y m status cell /\ ready l x y status /\
    application write l flags scratch (load 8 m slot) = Some (0x1000f0,stack l,status,chunks,cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = load 8 m slot)).
Proof.
  intros S X Y L F.
  destruct (source_and_both_paths P W respond tick w x y l write flags scratch m S X Y L F)
    as (a&b&c&n&v&lev&rc&out&cell&A&B&Init&Eval&_&_&(Place&_)&Call&App&_&Verdict).
  exists a,b,c,n,v,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|]. split; [exact Eval|].
  split; [exact Place|]. split; [exact Call|]. split; [|now split].
  pose proof (idle_call _ _ _ L X Y) as R. destruct (flag_correct _ _ X Y) as (V&_).
  destruct Verdict as [(Bad&_&->&_)|(Good&_&->&_)].
  - rewrite (proj2 V Bad) in R. exact R.
  - destruct (overflow_bit x y); [exfalso;exact (proj1 V eq_refl Good)|exact R].
Qed.
Print Assumptions idle_call.
Print Assumptions source_and_access.
