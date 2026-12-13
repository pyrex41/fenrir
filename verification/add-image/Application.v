(* Local application semantics. The fixed wrapper blocks are identified
   against the ELF, then interpreted by summaries of their loops and ABI.
   Refinement of each summary by architectural steps remains separate. *)
Require Import Link CheckedAdd AddFlag Image Call Loaded Request.
Open Scope Z_scope.

Definition wrapper :=
  [0xf81f0ffe;0xf9400002;0xd2800046;0xd2800000;
   0xaa0003e1;0xd2800000;0xd2800803;
   0x39400044;0x5100c084;0x7100049f;0x54000488;0xaa000480;0x91000442;
   0xf1000463;0x54ffff21;0xf10004c6;0x54fffe81;0x39400044;0x35000384;0x94000023;
   0xb50001e1;0xd10103ff;0xd2800802;
   0x92400003;0x9100c063;0xd1000442;0x38226be3;0xd341fc00;0xb5ffff62;
   0x910003e0;0xd2800801;0x97fffe0b;0x910103ff;0xd2800000;0x1400000d;
   0x100001c0;0xd28001e1;0x97fffe05;0xd0000020;0xf9402c00;0xd2800001;
   0x38616802;0x91000421;0x35ffffc2;0xd1000421;0x97fffdfd;0xd2800020;
   0xf84107fe;0xd65f03c0].

Definition addr (i:nat) := app + 4*Z.of_nat i.
Definition at_op i := nth i wrapper 0.
Definition target19 i := addr i + 4*signed (2^19) (field (at_op i) 32 (2^19)).
Definition adr i := addr i + signed (2^21)
    (field (at_op i) (2^29) 4 + 4 * field (at_op i) 32 (2^19)).

Theorem wrapper_loaded :
  code app 49 = Some wrapper /\
  target19 10 = addr 46 /\ target19 14 = addr 7 /\ target19 16 = addr 4 /\
  target19 18 = addr 46 /\ decode (addr 19) (at_op 19) = Call entry /\
  addr 20 = caller /\ target19 20 = addr 35 /\ target19 28 = addr 23 /\
  decode (addr 31) (at_op 31) = Call console /\
  decode (addr 34) (at_op 34) = Jump (addr 47) /\ adr 35 = app+196 /\
  decode (addr 37) (at_op 37) = Call console /\
  page (addr 38) (at_op 38) + 8 * field (at_op 39) 1024 4096 = slot /\
  target19 43 = addr 41 /\ decode (addr 45) (at_op 45) = Call console /\
  decode (console+12) 0x140001b8 = Jump syscall.
Proof. vm_compute. repeat split. Qed.

(* Application-level contract for an SPT caller. These bounds reserve
   the start-info cell in BSS, disjoint input and a 640-byte stack window.
   The continuation is a host boundary, with no jump into untrusted data. *)
Record launch := Launch { info:Z; cmd:Z; stack:Z; resume:Z; input:list Z }.
Definition valid (l:launch) x y :=
  info l = 0x108000 /\ resume l = 0x1000f0 /\
  0x120000 <= cmd l /\ cmd l + 129 <= modulus /\
  0x120000 <= stack l - 640 /\ stack l mod 16 = 0 /\ stack l < modulus /\
  (cmd l + 129 <= stack l - 640 \/ stack l <= cmd l) /\
  input l = request x y.

Theorem launch_exists x y : exists l, valid l x y.
Proof.
  exists (Launch 0x108000 0x131000 0x140000 0x1000f0 (request x y)).
  unfold valid. cbn [info resume stack cmd input]. unfold modulus. repeat split; try reflexivity; try lia.
Qed.

Fixpoint scan (fuel:nat) (p:Z) : option (list Z) :=
  match fuel with
  | O => None
  | S k =>
    match load_byte loads p with
    | Some (5,b) =>
      if b =? 0 then Some [] else
      match scan k (p+1) with Some t => Some (b::t) | None => None end
    | _ => None end
  end.

Definition site := removelast site_bytes.
Lemma scan_site : scan 128 message = Some site /\ (site ++ [0])%list = site_bytes.
Proof. vm_compute. split;reflexivity. Qed.

(* One host write per buffer. No retries or implicit success on short write.
   Model the host by a total function returning Linux's signed byte count. *)
Definition host := Z -> list Z -> Z.
Definition full_write (write:host) :=
  forall bs, (List.length bs <= 64)%nat -> write 1 bs = Z.of_nat (List.length bs).
Theorem host_exists : exists write, full_write write.
Proof. exists (fun _ bs => Z.of_nat (List.length bs)). intros bs H. reflexivity. Qed.

Fixpoint delivered (write:host) (chunks:list (list Z)) :=
  match chunks with
  | [] => true
  | b::rest => ((write 1 b =? Z.of_nat (List.length b)) && delivered write rest)%bool
  end.

Definition observation := (Z * Z * Z * list (list Z) * Z)%type.
Definition finish (write:host) (l:launch) (status cell:Z) chunks : option observation :=
  if delivered write chunks
  then Some (resume l,stack l,status,chunks,cell) else None.

Definition report (write:host) l (s:cpu) :=
  if ((pc s =? caller) && (sp s =? 0))%bool then
    if x1 s =? 0 then finish write l 0 (location s) [print_loop 64 (x0 s mod modulus) []]
    else match scan 128 (location s) with
         | Some bs => finish write l 1 (location s) [prefix;bs]
         | None => None end
  else None.

Definition application (write:host) l flags scratch old :=
  match registers (input l) with
  | Some (a,b) =>
    match execute 15 (start b a flags scratch old) with
    | Some s => report write l s
    | None => None end
  | None => None end.

Lemma enough k m s t : (k <= m)%nat -> execute k s = Some t -> execute m s = Some t.
Proof.
  revert m s. induction k; intros [|m] s L H; try lia;
    cbn [execute] in *; destruct (pc s =? caller); try assumption; try discriminate.
  destruct (step _ _) eqn:E; [eapply IHk; [lia|exact H]|discriminate].
Qed.

Lemma report_good write l z old : full_write write ->
  report write l (good z old) = Some (resume l,stack l,0,[bits z],old).
Proof.
  intro F. unfold report. change (finish write l 0 old [print_loop 64 (z mod modulus) []] = Some (resume l,stack l,0,[bits z],old)).
  rewrite print_digits,app_nil_r. unfold finish. cbn [delivered].
  rewrite F, Z.eqb_refl; [reflexivity|]. rewrite encode_length. lia.
Qed.

Lemma report_bad write l : full_write write ->
  report write l failed = Some (resume l,stack l,1,[prefix;site],message).
Proof.
  intro F. unfold report. cbn [failed pc sp x1 location].
  rewrite (proj1 scan_site). unfold finish. cbn [delivered].
  rewrite (F prefix), (F site), !Z.eqb_refl; [reflexivity|cbv;lia|cbv;lia].
Qed.

Theorem application_result P W respond tick (w:W) x y write l flags scratch old :
  stack_limit P = None -> I64 x -> I64 y -> valid l x y -> full_write write ->
  exists a b n v status chunks cell,
    represents a x /\ represents b y /\
    krun P W respond tick n
      (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
      VDone [] (Normal v) /\
    application write l flags scratch old =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    ((~ I64 (x+y) /\ v = overflow /\ status = 1 /\
      chunks = [prefix;site] /\ cell = message) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\ v = success str) /\
      status = 0 /\ chunks = [bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y (_ & LR & _ & _ & _ & _ & _ & _ & Input) F.
  unfold application. rewrite Input, (register_order _ _ X Y).
  destruct (for_every_pair P W respond tick w x y flags scratch old S X Y)
    as (a & b & n & v & k & t & A & B & Run & K & Exec & Result).
  rewrite (enough _ _ _ _ K Exec).
  destruct Result as [(Out & E & ->)|(InRange & Success & ->)].
  - exists a,b,n,v,1,[prefix;site],message.
    split; [exact A|]. split; [exact B|]. split; [exact Run|].
    split; [rewrite report_bad by assumption; now rewrite LR|].
    left. repeat split;auto.
  - exists a,b,n,v,0,[bits (x+y)],old.
    split; [exact A|]. split; [exact B|]. split; [exact Run|].
    split; [rewrite report_good by assumption; now rewrite LR|].
    right. split; [exact InRange|]. split; [exact Success|]. repeat split.
Qed.
Print Assumptions wrapper_loaded.
Print Assumptions launch_exists.
Print Assumptions host_exists.
Print Assumptions application_result.
