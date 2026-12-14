(* A straight-line segment must progress at every step, for every choice. *)
From Coq Require Import Lists.List.
Section Segments.
Variable state : Type.
Definition transition := state -> state -> Prop.
Fixpoint progresses (steps:list transition) (post:state -> Prop) (s:state) : Prop :=
  match steps with
  | nil => post s
  | op::more => (exists t, op s t) /\ forall t, op s t -> progresses more post t
  end.
Fixpoint follows_segment (steps:list transition) (s t:state) : Prop :=
  match steps with
  | nil => s=t
  | op::more => exists u, op s u /\ follows_segment more u t
  end.
Lemma segment_step op steps post s result :
  (forall t, op s t <-> t = result) ->
  progresses steps post result ->
  progresses (op::steps) post s.
Proof.
  intros K H. split;[exists result;apply K;reflexivity|].
  intros t Run. apply K in Run. now subst t.
Qed.
Lemma segment_compose xs ys post s :
  progresses xs (progresses ys post) s <-> progresses (xs ++ ys)%list post s.
Proof.
  revert s. induction xs as [|op more IH];intro s;[reflexivity|].
  cbn [progresses app]. split;intros (Ex&All);split;try assumption.
  - intros t H. apply IH. now apply All.
  - intros t H. apply IH. now apply All.
Qed.
Lemma segment_result steps post s :
  progresses steps post s ->
  (exists t, follows_segment steps s t) /\
  forall t, follows_segment steps s t -> post t.
Proof.
  revert s. induction steps as [|op more IH]; intros s H.
  - split;[exists s;reflexivity|]. intros t E. change (s=t) in E. now subst t.
  - destruct H as ((u&U)&All). split.
    + destruct (proj1 (IH u (All u U))) as (t&T). exists t,u. now split.
    + intros t (v&V&T). exact (proj2 (IH v (All v V)) t T).
Qed.
End Segments.
Print Assumptions segment_step.
Print Assumptions segment_compose.
Print Assumptions segment_result.
