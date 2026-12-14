From Coq Require Import Lists.List.
Require Import JoinProof Segment TransferPath.

Definition enabled d p :=
  match orient d p with
  | (Full, Empty) => true
  | _ => false
  end.

Lemma enabled_exact d p : enabled d p = true <->
  allowed (fst (orient d p)) (snd (orient d p)).
Proof. destruct d, p as [s t]; destruct s, t; cbv; intuition discriminate. Qed.

Fixpoint execute directions p :=
  match directions with
  | nil => Some p
  | cons d ds =>
      if enabled d p then execute ds (orient d (Empty, Full)) else None
  end.

Theorem execute_endpoint ds p q :
  execute ds p = Some q <-> follows_segment pair (program ds) p q.
Proof.
  revert p. induction ds as [|d ds IH]; intro p.
  - cbn [execute program map follows_segment]. split; congruence.
  - change ((if enabled d p then execute ds (orient d (Empty, Full)) else None) = Some q
            <-> exists u, step d p u /\ follows_segment pair (program ds) u q).
    destruct (enabled d p) eqn:E.
    + rewrite IH. split.
      * intro Rest. exists (orient d (Empty, Full)). split; [|exact Rest].
        apply step_exact. split; [now apply enabled_exact|reflexivity].
      * intros (u & Step & Rest). apply step_exact in Step. now destruct Step as [_ ->].
    + split; [discriminate|]. intros (u & Step & _). apply step_exact in Step.
      destruct Step as [Ready _]. apply enabled_exact in Ready. congruence.
Qed.

Theorem execute_admission ds p : (exists q, execute ds p = Some q) <-> accepts ds p.
Proof.
  revert p. induction ds as [|d ds IH]; intro p.
  - change ((exists q, Some p = Some q) <-> True). split; [trivial|eauto].
  - rewrite accepts_cons. cbn [execute]. destruct (enabled d p) eqn:E.
    + rewrite IH. split; [intro H; split; [now apply enabled_exact|exact H]|tauto].
    + split.
      * intros [q H]. discriminate.
      * intros [Ready _]. apply enabled_exact in Ready. congruence.
Qed.

(* The two branch prefixes must execute before their common suffix is examined. *)
Definition observe p left right suffix : option (pair * option pair) :=
  match execute left p, execute right p with
  | Some a, Some b => let joined := join_pair a b in Some (joined, execute suffix joined)
  | _, _ => None
  end.

Print Assumptions execute_endpoint.
Print Assumptions execute_admission.
