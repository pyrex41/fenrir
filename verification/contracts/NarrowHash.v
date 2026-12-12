(* Arithmetic correspondence for narrow-hash.shen, independently of the
   remaining Shen-to-KLambda and executable checker obligations. *)
From Coq Require Import List ZArith NArith Lia.
From Buri Require Import Observation ContractCert.
Import ListNotations Observation.Observation ContractCert.ContractCert.
Open Scope Z_scope.

Definition fits (x : Z) := 0 <= x < hprime.
Definition represents (x y : Z) := fits x /\ exists k, y = hprime*k + x.
Definition plus (x y : Z) :=
  let gap := hprime - y in if gap <=? x then x - gap else x + y.

Lemma self_rep : forall x, fits x -> represents x x.
Proof. intros x H. split; [exact H|exists 0; ring]. Qed.

Lemma plus_rep : forall a b x y,
  represents a x -> represents b y -> represents (plus a b) (x+y).
Proof.
  intros a b x y [A [k ->]] [B [m ->]].
  unfold plus, represents, fits in *.
  destruct (hprime-b <=? a) eqn:E.
  - apply Z.leb_le in E. split; [lia|exists (k+m+1); ring].
  - apply Z.leb_gt in E. split; [lia|exists (k+m); ring].
Qed.

Fixpoint times (x : Z) (k : nat) : Z :=
  match k with O => x | S n => times (plus x x) n end.
Fixpoint scale (k : nat) : Z :=
  match k with O => 1 | S n => 2 * scale n end.

Lemma times_rep : forall n x y, represents x y -> represents (times x n) (y*scale n).
Proof.
  induction n; intros x y H; cbn [times scale].
  - now rewrite Z.mul_1_r.
  - replace (y*(2*scale n)) with ((y+y)*scale n) by ring.
    apply IHn, plus_rep; assumption.
Qed.

Definition step (h c : Z) := plus (plus (times h 8) h) (c+1).
Lemma step_correct : forall h c, fits h -> fits (c+1) ->
  fits (step h c) /\ step h c = (h*257+(c+1)) mod hprime.
Proof.
  intros h c H C.
  pose proof (self_rep h H) as R.
  pose proof (plus_rep _ _ _ _ (plus_rep _ _ _ _ (times_rep 8 _ _ R) R) (self_rep _ C)) as [F [k E]].
  change (scale 8) with 256 in E.
  split; [exact F|].
  apply Z.mod_unique_pos with (q:=k); [exact F|].
  replace (h*257+(c+1)) with (h*256+h+(c+1)) by ring. exact E.
Qed.

Local Opaque step.
Fixpoint narrow (h : Z) (xs : text) {struct xs} : Z :=
  match xs with
  | [] => h
  | c :: tail => narrow (step h (Z.of_N c)) tail
  end.

Theorem narrow_correct : forall xs h, fits h ->
  Forall (fun c => fits (Z.of_N c + 1)) xs ->
  narrow h xs = lh_go h xs.
Proof.
  induction xs; intros h H All; [reflexivity|].
  inversion All; subst. cbn [narrow lh_go].
  destruct (step_correct h (Z.of_N a) H ltac:(assumption)) as [B E].
  rewrite <- E. apply IHxs; assumption.
Qed.
Print Assumptions narrow_correct.
