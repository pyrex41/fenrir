(* Lift a whole register segment while threading an unchanged companion state. *)
Require Import Segment.
Section Lift.
Variables A B : Type.
Definition keep_second (op:transition A) : transition (A * B) :=
  fun s t => op (fst s) (fst t) /\ snd t = snd s.

Lemma lift_progress steps post s (b:B) :
  progresses A steps post s ->
  progresses (A * B) (List.map keep_second steps)
    (fun t => post (fst t) /\ snd t = b) (s,b).
Proof.
  revert s. induction steps as [|op more IH]; intros s H.
  - now split.
  - destruct H as ((u&U)&All). split.
    + exists (u,b). now split.
    + intros [t c] [T E]. cbn in E. subst c. exact (IH t (All t T)).
Qed.
End Lift.
Print Assumptions lift_progress.
