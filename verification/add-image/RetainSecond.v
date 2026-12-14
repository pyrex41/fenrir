Require Import Segment SegmentLift.
Section Frame.
Variables A B : Type.
Lemma retain_second steps post (s:A * B) :
  progresses (A * B) (List.map (keep_second A B) steps) post s ->
  progresses (A * B) (List.map (keep_second A B) steps)
    (fun t => post t /\ snd t = snd s) s.
Proof.
  revert s. induction steps as [|op more IH];intros s H.
  - now split.
  - destruct H as (Ex&All). split;[exact Ex|].
    intros t T. rewrite <- (proj2 T). exact (IH t (All t T)).
Qed.
End Frame.
Print Assumptions retain_second.
