(* Local functional model. Offsets in bytes, disjoint numbered X registers,
   immutable aligned ordinary memory. None denotes a fault. *)
From Coq Require Import ZArith Bool.
Open Scope Z_scope.

Definition regs := Z -> Z.
Definition heap := Z -> option Z.
Definition put (r : regs) (d w : Z) : regs :=
  fun i => if i =? d then w else r i.
Definition read64 (m : heap) (x : Z) : option Z :=
  if (0 <=? x) && (x <=? 2^64 - 8) && (x mod 8 =? 0)
  then m x else None.

Definition ldr (m : heap) (base d n : Z) (r : regs) : option regs :=
  match read64 m (r base + n) with
  | Some w => Some (put r d w)
  | None => None
  end.

Definition scalar m base a b n r :=
  match ldr m base a n r with
  | Some t => ldr m base b (n + 8) t
  | None => None
  end.

Definition ldp (m : heap) (base a b n : Z) (r : regs) : option regs :=
  let p := r base + n in
  if a =? b then None else
  match read64 m p, read64 m (p + 8) with
  | Some x, Some y => Some (put (put r a x) b y)
  | _, _ => None
  end.

(* Individual THORN rules, proved by execution. The search must supply
   the intermediate state, preserved base, and common result. *)
Lemma unchanged (r : regs) d w base p :
  d <> base -> r base = p -> put r d w base = p.
Proof.
  intros H E. unfold put.
  destruct (base =? d) eqn:T. apply Z.eqb_eq in T. congruence. exact E.
Qed.

Lemma one m base d n (r : regs) p w :
  r base = p -> read64 m (p + n) = Some w ->
  ldr m base d n r = Some (put r d w).
Proof. intros H E. unfold ldr. now rewrite H, E. Qed.

Lemma two m base a b n r t u :
  ldr m base a n r = Some t -> ldr m base b (n+8) t = Some u ->
  scalar m base a b n r = Some u.
Proof. intros H E. unfold scalar. now rewrite H. Qed.

Lemma paired m base a b n (r : regs) p x y :
  a <> b -> r base = p ->
  read64 m (p+n) = Some x -> read64 m (p+(n+8)) = Some y ->
  ldp m base a b n r = Some (put (put r a x) b y).
Proof.
  intros H E L R. unfold ldp. apply Z.eqb_neq in H.
  now rewrite H, E, L, <- Z.add_assoc, R.
Qed.

Definition safe_same (base a b n : Z) :=
  forall m (r : regs) lo hi,
    read64 m (r base+n) = Some lo ->
    read64 m (r base+(n+8)) = Some hi ->
    exists u, scalar m base a b n r = Some u /\ ldp m base a b n r = Some u.

(* No readability premise for equivalence. In this model a fault is
   observable as None, without a faulting PC or partial register state. *)
Definition equivalent (base a b n : Z) :=
  forall m r, scalar m base a b n r = ldp m base a b n r.

Lemma all_states base a b n :
  a <> b -> a <> base -> safe_same base a b n -> equivalent base a b n.
Proof.
  intros H D safe m r. apply Z.eqb_neq in H.
  destruct (read64 m (r base+n)) as [lo|] eqn:L.
  - destruct (read64 m (r base+(n+8))) as [hi|] eqn:R.
    + destruct (safe m r lo hi L R) as [u [S P]]. now rewrite S, P.
    + unfold scalar, ldr, ldp.
      now rewrite H, L, (unchanged r a lo base (r base) D eq_refl),
                  <- Z.add_assoc, R.
  - unfold scalar, ldr, ldp. now rewrite H, L.
Qed.

(* LDR unsigned offset and LDP signed offset, 64-bit, no writeback.
   We admit only positive LDP offsets and registers x0 through x30. *)
Definition enc_ldr base d n := 0xf9400000 + (n / 8) * 1024 + base * 32 + d.
Definition enc_ldp base a b n :=
  0xa9400000 + (n / 8) * 32768 + b * 1024 + base * 32 + a.
Definition xreg i := (0 <=? i) && (i <? 31).
Definition matches x y z base a b n :=
  xreg base && xreg a && xreg b && negb (a =? b) && negb (a =? base) &&
  (8 <=? n) && (n <=? 504) && (n mod 8 =? 0) &&
  (x =? enc_ldr base a n) && (y =? enc_ldr base b (n+8)) &&
  (z =? enc_ldp base a b n).

Definition certified x y z :=
  exists base a b n, matches x y z base a b n = true /\
    read64 (fun _ => Some 0) (0+n) = Some 0 /\
    read64 (fun _ => Some 0) (0+(n+8)) = Some 0 /\
    safe_same base a b n /\ equivalent base a b n.

(* Inhabited premises and concrete failures if either key guard is removed. *)
Definition zero : regs := fun _ => 0.
Definition cells : heap := fun i =>
  if i =? 8 then Some 32 else if i =? 16 then Some 7 else None.
Example live : scalar cells 0 1 2 8 zero = Some (put (put zero 1 32) 2 7) /\
               ldp cells 0 1 2 8 zero = Some (put (put zero 1 32) 2 7).
Proof. split; reflexivity. Qed.
Example clobber : scalar cells 0 0 2 8 zero = None /\
                  ldp cells 0 0 2 8 zero = Some (put (put zero 0 32) 2 7).
Proof. split; reflexivity. Qed.
Example short : read64 cells 16 = Some 7 /\ ldp cells 0 1 2 16 zero = None.
Proof. split; reflexivity. Qed.
