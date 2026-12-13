Require Import JoinBits.
Inductive state := Empty | Full | Either | Untracked.

Definition bits s := match s with
  | Empty => (false,false) | Full => (false,true)
  | Either => (true,false) | Untracked => (true,true) end.

Definition decode a b := match a,b with
  | false,false => Empty | false,true => Full
  | true,false => Either | true,true => Untracked end.

Definition merge x y :=
  let '(a,b) := bits x in let '(c,d) := bits y in
  decode (bit0 a b c d) (bit1 a b c d).

(* Independent location semantics. An untracked location offers no guarantee. *)
Definition le x y := x = y \/ y = Untracked \/ (x <> Untracked /\ y = Either).

Theorem least_upper_bound x y z :
  le (merge x y) z <-> le x z /\ le y z.
Proof. destruct x,y,z; unfold le; simpl; intuition discriminate. Qed.

Definition allowed source destination := source = Full /\ destination = Empty.

Theorem move_after_join a b c d :
  allowed (merge a b) (merge c d) <-> allowed a c /\ allowed b d.
Proof. destruct a,b,c,d; unfold allowed; simpl; intuition discriminate. Qed.

Definition move (before after : state * state) :=
  allowed (fst before) (snd before) /\ after = (Empty,Full).

Theorem transfer a b c d out :
  move (merge a b, merge c d) out <->
  move (a,c) out /\ move (b,d) out.
Proof. unfold move. cbn [fst snd]. pose proof (move_after_join a b c d). tauto. Qed.

Theorem no_second_move before middle after :
  move before middle -> ~ move middle after.
Proof. intros [_ ->] [[H K] _]. first [discriminate H | discriminate K]. Qed.

Print Assumptions least_upper_bound.
Print Assumptions move_after_join.
Print Assumptions transfer.
Print Assumptions no_second_move.

Definition count s := match s with Full => 1 | _ => 0 end.
Definition owned (p:state * state) := count (fst p) + count (snd p).
Theorem conservation before after :
  move before after -> owned before = owned after.
Proof. intros [[A B] ->]. unfold owned. rewrite A,B. reflexivity. Qed.
Print Assumptions conservation.
