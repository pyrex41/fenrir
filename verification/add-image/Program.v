(* Source to bounded-profile local interpreter. No architectural theorem is
   exported by this module. The program is fixed, the operands are not. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Agreement.
Open Scope Z_scope.

Definition from_source bytes a b :=
  match recognize bytes with
  | None => None
  | Some (l,r) => Some (Cfg (Ret (VPartial (t "dm.run") []))
    [KApply [state_for l r a b;values [VSym (t "replies")];int 128]] linked)
  end.

Theorem local_program P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    application write l flags scratch old = Some (0x1000f0, stack l, status, chunks, cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ cell = message) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\
       observe v = Some (expected (outcome_ok str) "value")) /\
      status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (agreement P W respond tick w x y l write flags scratch old S X Y L F)
    as (a&b&n&v&status&chunks&cell&A&B&Run&App&Result).
  exists a,b,(first a b),n,v,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split.
  - unfold from_source,first. destruct exact_source as (R & _ & _ & _ & _ & _ & I).
    rewrite R. reflexivity.
  - split; [exact Run|]. split; [exact App|exact Result].
Qed.
Print Assumptions local_program.
