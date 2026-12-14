(* Composition and a branch that distinguishes progress from endpoint coverage. *)
From Coq Require Import Lists.List.
Require Import Segment.
Section Bind.
Variable state : Type.
Variable P Q : state -> Prop.
Lemma segment_map steps s :
  progresses state steps P s ->
  (forall t, P t -> Q t) -> progresses state steps Q s.
Proof.
  revert s. induction steps as [|op more IH];intros s H K.
  - exact (K s H).
  - destruct H as (Ex&All). split;[exact Ex|].
    intros t T. exact (IH t (All t T) K).
Qed.

Lemma segment_bind xs ys s :
  progresses state xs P s ->
  (forall t, P t -> progresses state ys Q t) ->
  progresses state (xs ++ ys)%list Q s.
Proof.
  intros H Step. apply segment_compose.
  revert s H. induction xs as [|op more IH];intros s H.
  - exact (Step s H).
  - destruct H as (Ex&All). split;[exact Ex|].
    intros t T. exact (IH t (All t T)).
Qed.
End Bind.

Definition fork (_ _:bool) := True.
Definition only_true (s t:bool) := s = true /\ t = true.
Definition partial_path := (fork :: only_true :: nil)%list.
Lemma endpoints_are_insufficient :
  (exists t, follows_segment bool partial_path false t) /\
  (forall t, follows_segment bool partial_path false t -> t = true) /\
  ~ progresses bool partial_path (fun t => t = true) false.
Proof.
  split.
  - exists true,true. split;[exact I|]. exists true. now repeat split.
  - split.
    + intros t (u&_&v&(_&V)&E). change (v=t) in E. now rewrite <- E.
    + intros (_&All). destruct (All false I) as ((t&(H&_))&_). discriminate.
Qed.
Print Assumptions segment_map.
Print Assumptions segment_bind.
Print Assumptions endpoints_are_insufficient.
