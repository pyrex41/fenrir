(* Connect the request to quiet command parsing and the Linux SPT boundary.
   The launch still assumes that Solo5 supplies writable stack and start
   information and that its other initialization steps preserve the request. *)
Require Import Link CheckedAdd AddFlag Image Call Run Loaded Request Application
  SourceData Source Program Exit.
Open Scope Z_scope.

Definition white b := ((b =? 32) || (narrow (b-9) <=? 4))%bool.
Fixpoint spaces input :=
  match input with
  | [] => []
  | b::rest => if white b then spaces rest else input
  end.

Definition quiet := map Z.of_N (t "--solo5:quiet").
Definition arguments x y := (quiet ++ [32] ++ request x y)%list.

Fixpoint match_option (name input:list Z) :=
  match name,input with
  | [],b::rest => if white b then Some (spaces rest) else None
  | c::cs,b::rest => if c =? b then match_option cs rest else None
  | _,_ => None end.

(* One quiet argument followed by the program input. After skipping the
   separator, the first ASCII digit cannot begin another Solo5 option. *)
Definition parse_quiet args :=
  match match_option quiet args with
  | Some (b::rest) =>
    if b =? 45 then None else Some (0,b::rest)
  | _ => None end.

Lemma ascii_bits n u :
  Forall (fun d => d=48 \/ d=49) (encode n u).
Proof.
  revert u. induction n; intro u; [constructor|].
  cbn [encode]. apply Forall_app. split; [apply IHn|].
  constructor; [pose proof (Z.mod_pos_bound u 2 ltac:(lia)); lia|constructor].
Qed.

Lemma parse_request x y : parse_quiet (arguments x y) = Some (0,request x y).
Proof.
  unfold parse_quiet, arguments.
  change (match spaces (request x y) with
          | [] => None
          | b::rest => if b =? 45 then None else Some (0,b::rest)
          end = Some (0,request x y)).
  unfold request,bits.
  pose proof (ascii_bits 64 (x mod modulus)) as D.
  pose proof (encode_length 64 (x mod modulus)) as L.
  destruct (encode 64 (x mod modulus)); [discriminate|].
  inversion D as [|? ? [E|E] _];subst;reflexivity.
Qed.

Theorem quiet_process P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    application write l flags scratch old = Some (0x1000f0, stack l, status, chunks, cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [prefix;site] /\ cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (local_program P W respond tick w x y l write flags scratch old S X Y L F)
    as (a&b&c&n&v&status&chunks&cell&A&B&Init&R&App&Verdict).
  exists a,b,c,n,v,0,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|].
  split; [exact R|]. split.
  - destruct L as (_ & _ & _ & _ & _ & _ & _ & _ & E).
    rewrite E. apply parse_request.
  - split; [exact App|]. split; [|exact Verdict].
    apply quiet_exit. destruct Verdict as [(_&_&Z&_)|(_&_&Z&_)];auto.
Qed.
Print Assumptions parse_request.
Print Assumptions quiet_process.
