(* Source to bounded-profile local interpreter. No architectural theorem is
   exported by this module. The program is fixed, the operands are not. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Agreement.
Require Import Program CaptureWire.
Open Scope Z_scope.

Definition from_packet xs bytes a b :=
  match restore_capture xs, recognize bytes with
  | Some st, Some (l,r) => Some (Cfg (Ret (VPartial (t "dm.run") []))
    [KApply [state_for l r a b;values [VSym (t "replies")];int 128]] st)
  | _,_ => None
  end.

Theorem restored_program xs P W respond tick (w:W) x y l write flags scratch old :
  accept_store xs = true -> stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v status chunks cell,
    represents a x /\ represents b y /\
    from_packet xs source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    application write l flags scratch old = Some (0x1000f0, stack l, status, chunks, cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ cell = message) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\
       observe v = Some (expected (outcome_ok str) "value")) /\
      status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros A S X Y L F.
  unfold from_packet. rewrite (restore_exact _ A).
  exact (local_program P W respond tick w x y l write flags scratch old S X Y L F).
Qed.
Print Assumptions restored_program.
