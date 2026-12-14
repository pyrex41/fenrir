(* Compose arbitrary finite sequences of transfers between two locations. *)
From Coq Require Import Lists.List Lia.
Require Import Segment SegmentBind JoinProof.
Definition pair := (state * state)%type.
Definition flip (p:pair) := (snd p,fst p).
Definition join_pair (p q:pair) := (merge (fst p) (fst q), merge (snd p) (snd q)).
Definition orient (forward:bool) (p:pair) := if forward then p else flip p.
Definition step (forward:bool) (p q:pair) :=
  move (orient forward p) (orient forward q).
Definition program (directions:list bool) := map step directions.
Definition accepts directions := progresses pair (program directions) (fun _ => True).

Lemma step_exact d p q :
  step d p q <-> allowed (fst (orient d p)) (snd (orient d p)) /\
    q = orient d (Empty,Full).
Proof.
  destruct d,p,q;unfold step,move,orient,flip;cbn;intuition congruence.
Qed.

Lemma accepts_cons d ds p :
  accepts (d::ds) p <->
  allowed (fst (orient d p)) (snd (orient d p)) /\
  accepts ds (orient d (Empty,Full)).
Proof.
  split.
  - intros ((t&T)&All). pose proof (All t T) as Rest.
    apply step_exact in T. destruct T as (A&->). now split.
  - intros (A&H). split.
    + exists (orient d (Empty,Full)). apply step_exact. now split.
    + intros t T. apply step_exact in T. destruct T as (_&->). exact H.
Qed.

Theorem join_paths ds p q :
  accepts ds (join_pair p q) <-> accepts ds p /\ accepts ds q.
Proof.
  destruct ds as [|d ds];[cbn [accepts program map progresses];tauto|].
  rewrite !accepts_cons. destruct d,p,q;cbn [orient flip join_pair fst snd];
    rewrite move_after_join;tauto.
Qed.

Theorem path_conservation ds p q :
  follows_segment pair (program ds) p q -> owned p = owned q.
Proof.
  revert p. induction ds as [|d ds IH]; intros p H.
  - change (p=q) in H. now subst p.
  - destruct H as (u&Step&Rest). rewrite <- (IH u Rest).
    unfold step in Step. apply conservation in Step.
    destruct d,p,u;unfold owned,orient,flip in *;cbn in *;lia.
Qed.

Theorem path_progress ds p :
  accepts ds p -> exists q, follows_segment pair (program ds) p q /\ owned p = owned q.
Proof.
  intro A. destruct (proj1 (segment_result pair (program ds) (fun _ => True) p A)) as (q&Q).
  exists q. split;[exact Q|exact (path_conservation ds p q Q)].
Qed.

Theorem repeated_transfer d ds p : ~ accepts (d::d::ds) p.
Proof.
  rewrite !accepts_cons. destruct d;cbn [orient flip fst snd];unfold allowed;intuition discriminate.
Qed.
Print Assumptions step_exact.
Print Assumptions accepts_cons.
Print Assumptions join_paths.
Print Assumptions path_conservation.
Print Assumptions path_progress.
Print Assumptions repeated_transfer.
