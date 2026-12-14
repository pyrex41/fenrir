(* The run relation takes neither a predicted digit count nor the sum. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes Segment QuietMemory DecimalLoop DecimalInduction
  DecimalEntry DecimalSelect DecimalObserve DecimalReleasePath DecimalSuccess
  DecimalDigits DecimalFinalFrame DecimalAnsweredExit.
Require DecimalImage.
Import Defs.
Open Scope Z.

Section Repeat.
Variable S:Type.
Variable step:S -> S -> Prop.
Variable again:S -> bool.
Inductive repeat_run : S -> S -> Prop :=
| StopAt s t : step s t -> again t = false -> repeat_run s t
| MoreAt s t u : step s t -> again t = true -> repeat_run t u -> repeat_run s u.

Lemma repeat_result post s :
  terminates S step again post s ->
  (exists t, repeat_run s t) /\ forall t, repeat_run s t -> post t.
Proof.
  intro H. split.
  - revert s H. fix IH 2. intros s H. destruct H as [s [t T] Next].
    destruct (Next t T) as [Continue Stop]. destruct (again t) eqn:B.
    + destruct (IH t (Continue eq_refl)) as (u&U).
      exists u. eapply MoreAt;[exact T|exact B|exact U].
    + exists t. now apply StopAt.
  - intros t R. induction R as [s t T B|s t u T B R IH].
    + destruct H as [s _ Next]. exact (proj2 (Next t T) B).
    + destruct H as [s _ Next]. exact (IH (proj1 (Next t T) B)).
Qed.
End Repeat.

Definition successful_run write rs ram last out chunk :=
  exists first done sign bytes sent after released,
    enter_digits rs first /\
    repeat_run loop_state body_step take_loop (first,ram) done /\
    choose_sign (fst done) (snd done) bytes sign /\
    write_path write sign bytes sent after chunk /\
    follows_segment regstate release_path sent released /\
    exit_run_from released after last out.

Theorem success_result write z rs ram :
  (exists first, enter_digits rs first) ->
  (forall first, enter_digits rs first ->
    terminates loop_state body_step take_loop (finish_zero write z ram) (first,ram)) ->
  (exists last out chunk, successful_run write rs ram last out chunk) /\
  forall last out chunk, successful_run write rs ram last out chunk ->
    chunk = decimal_output z /\ exit_seen (Ox"0000000000000000") last /\
    load 8 out DecimalImage.slot = load 8 ram DecimalImage.slot /\
    log_level out = log_level ram.
Proof.
  intros (first&First) Loop. split.
  - destruct (repeat_result _ _ _ _ _ (Loop first First)) as ((done&D)&End).
    destruct (End done D) as ((bytes&sign&S)&Send).
    destruct (Send bytes sign S) as (_&(sent&after&chunk&W)&Release).
    destruct (Release sent after chunk W) as (_&_&Path).
    destruct (segment_result _ _ _ _ Path) as ((released&P)&Exit).
    destruct (proj1 (answered_exit _ _ _ (Exit released P))) as (last&out&E).
    exists last,out,chunk,first,done,sign,bytes,sent,after,released.
    exact (conj First (conj D (conj S (conj W (conj P E))))).
  - intros last out chunk (f&done&sign&bytes&sent&after&released&F&D&S&W&P&E).
    destruct (proj2 (repeat_result _ _ _ _ _ (Loop f F)) done D) as (_&Send).
    destruct (Send bytes sign S) as (Ready&_&Release).
    destruct (Release sent after chunk W) as (Exact&Same&Path).
    pose proof (proj2 (segment_result _ _ _ _ Path) released P) as Exit.
    destruct (proj2 (answered_exit _ _ _ Exit) last out E) as (Eq&Seen).
    split;[exact Exact|]. split;[exact Seen|]. rewrite Eq,Same.
    exact (decimal_send_ready_preserves z ram sign bytes Ready).
Qed.
Print Assumptions success_result.
