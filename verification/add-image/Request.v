(* Byte-level contract for the two loops in request.S. The input buffer has
   exactly 128 ASCII bits and a NUL. Encode from the low end, consume from
   the high end. No assumption that a representing buffer exists. *)
Require Import Link CheckedAdd AddFlag Call.
Open Scope Z_scope.

Fixpoint encode (n:nat) (u:Z) : list Z :=
  match n with
  | O => []
  | S k => encode k (u/2) ++ [48 + u mod 2]
  end%list.

Fixpoint consume (n:nat) (acc:Z) (src:list Z) : option (Z * list Z) :=
  match n,src with
  | O,_ => Some (acc,src)
  | S k,d::ds =>
    let bit := d-48 in
    let next := 2*acc + bit in
    if (((bit =? 0) || (bit =? 1)) && (next <? modulus))%bool
    then consume k next ds else None
  | _,_ => None
  end.

Lemma consume_succ n a s b rest :
  consume n a s = Some (b,rest) ->
  consume (S n) a s = consume 1 b rest.
Proof.
  revert a s. induction n as [|n IH]; intros a s H.
  - inversion H. reflexivity.
  - destruct s; [discriminate|]. cbn [consume] in H.
    destruct (_ && _)%bool eqn:E; [|discriminate].
    cbn [consume]. rewrite E. now apply IH.
Qed.

Lemma encode_length n u : List.length (encode n u) = n.
Proof.
  revert u. induction n; intro u; [reflexivity|].
  cbn [encode]. rewrite app_length, IHn. cbn. lia.
Qed.

Lemma consume_encode n u tail :
  (n <= 64)%nat -> 0 <= u < 2^(Z.of_nat n) ->
  consume n 0 (encode n u ++ tail)%list = Some (u, tail).
Proof.
  revert u tail. induction n as [|n IH]; intros u tail H B.
  - change (0 <= u < 1) in B. replace u with 0 by lia. reflexivity.
  - rewrite Nat2Z.inj_succ, Z.pow_succ_r in B by lia.
    assert (L : 2^Z.of_nat n <= 2^63) by (apply Z.pow_le_mono_r;lia).
    pose proof (Z.div_mod u 2 ltac:(lia)).
    pose proof (Z.mod_pos_bound u 2 ltac:(lia)).
    cbn [encode]. rewrite <- app_assoc.
    erewrite consume_succ by (apply IH;lia).
    change ((if (((48 + u mod 2 - 48 =? 0) || (48 + u mod 2 - 48 =? 1)) &&
                  (2*(u/2) + (48 + u mod 2 - 48) <? modulus))%bool
            then Some (2*(u/2) + (48 + u mod 2 - 48), tail) else None) = Some (u,tail)).
    replace (48 + u mod 2 - 48) with (u mod 2) by lia.
    replace (2 * (u / 2) + u mod 2) with u by lia.
    assert (U : (u <? modulus) = true) by (apply Z.ltb_lt; unfold modulus;lia).
    rewrite U. destruct (Z.eq_dec (u mod 2) 0).
    + rewrite e. reflexivity.
    + replace (u mod 2) with 1 by lia. reflexivity.
Qed.

Definition bits z := encode 64 (z mod modulus).
Definition request x y := (bits x ++ bits y ++ [0])%list.
Definition parse (src:list Z) :=
  match consume 64 0 src with
  | Some (a,rest) =>
    match consume 64 0 rest with
    | Some (b,[c]) =>
      if c =? 0 then Some (low_signed a,low_signed b) else None
    | _ => None end
  | _ => None end.

Lemma round_trip x : I64 x -> low_signed (x mod modulus) = x.
Proof.
  intro X. apply (residue _ (-(x / modulus))); [exact X|].
  pose proof (Z.div_mod x modulus ltac:(unfold modulus;lia)). lia.
Qed.

Theorem placement x y :
  I64 x -> I64 y ->
  List.length (request x y) = 129%nat /\ parse (request x y) = Some (x,y).
Proof.
  intros X Y. unfold request,bits. split.
  - rewrite !app_length, !encode_length. reflexivity.
  - unfold parse. rewrite !consume_encode by
      (try lia; apply Z.mod_pos_bound; unfold modulus;lia).
    rewrite !round_trip by assumption. reflexivity.
Qed.
Print Assumptions placement.

(* Connect the accumulator bound in consume to ORR with a shifted operand.
   The high bits can be discarded after OR because the low bit is separate. *)
Lemma orr_bit a d :
  (d = 0 \/ d = 1) -> 2*a+d < modulus -> 0 <= a ->
  Z.lor d (Z.shiftl a 1) mod modulus = 2*a+d.
Proof.
  intros B H P. rewrite Z.shiftl_mul_pow2 by lia. change (2^1) with 2.
  assert (C:Z.land d (a*2) = 0).
  { destruct B as [->| ->]; [reflexivity|].
    rewrite Z.land_comm. change 1 with (Z.ones 1).
    rewrite Z.land_ones by lia. apply Z.mod_mul. lia. }
  rewrite <- Z.lxor_lor, <- Z.add_nocarry_lxor by assumption.
  rewrite Z.mod_small;lia.
Qed.

Fixpoint read_loop (n:nat) (acc:Z) (src:list Z) : option (Z * list Z) :=
  match n,src with
  | O,_ => Some (acc,src)
  | S k,d::ds =>
    let w4 := (d-48) mod 2^32 in
    if 1 <? w4 then None
    else read_loop k (Z.lor w4 (Z.shiftl acc 1) mod modulus) ds
  | _,_ => None
  end.

Lemma read_loop_safe n a src b rest :
  0 <= a -> consume n a src = Some (b,rest) ->
  read_loop n a src = Some (b,rest).
Proof.
  revert a src. induction n as [|n IH]; intros a src P C; [exact C|].
  destruct src as [|d ds]; [discriminate|]. cbn [consume] in C.
  destruct (_ && _)%bool eqn:G; [|discriminate].
  apply Bool.andb_true_iff in G. destruct G as [B L].
  apply Bool.orb_true_iff in B. rewrite !Z.eqb_eq in B. apply Z.ltb_lt in L.
  cbn [read_loop]. rewrite (Z.mod_small (d-48) (2^32)) by lia.
  rewrite (proj2 (Z.ltb_ge 1 (d-48)) ltac:(lia)). rewrite orr_bit by assumption. apply IH; [lia|exact C].
Qed.

Definition registers src :=
  match read_loop 64 0 src with
  | Some (x1,r) =>
    match read_loop 64 0 r with
    | Some (x0,[c]) =>
      if c =? 0 then Some (low_signed x0,low_signed x1) else None
    | _ => None end
  | _ => None end.

Theorem register_order x y :
  I64 x -> I64 y -> registers (request x y) = Some (y,x).
Proof.
  intros X Y. unfold registers,request,bits.
  rewrite (read_loop_safe _ 0 _ _ _ ltac:(lia)
      (consume_encode 64 (x mod modulus) _ ltac:(lia) (Z.mod_pos_bound x modulus ltac:(unfold modulus;lia)))).
  rewrite (read_loop_safe _ 0 _ _ _ ltac:(lia)
      (consume_encode 64 (y mod modulus) _ ltac:(lia) (Z.mod_pos_bound y modulus ltac:(unfold modulus;lia)))).
  rewrite !round_trip by assumption. reflexivity.
Qed.

Fixpoint print_loop (n:nat) (x0:Z) (buf:list Z) : list Z :=
  match n with
  | O => buf
  | S k => print_loop k (Z.shiftr x0 1) ((48 + Z.land x0 1)::buf)
  end.

Lemma print_digits n u buf :
  print_loop n u buf = (encode n u ++ buf)%list.
Proof.
  revert u buf. induction n as [|n IH]; intros u buf; [reflexivity|].
  cbn [print_loop encode]. rewrite IH, <- app_assoc.
  rewrite Z.shiftr_div_pow2 by lia.
  change (Z.land u 1) with (Z.land u (Z.ones 1)).
  rewrite Z.land_ones by lia. reflexivity.
Qed.
Print Assumptions register_order.
Print Assumptions print_digits.
