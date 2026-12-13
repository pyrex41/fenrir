(* An iteration includes the byte read, counter increment and branch.
   The count at branch exit includes the last zero byte. *)
Require Import Link Image Loaded Application FrameBytes DiagnosticBytes.
Open Scope Z_scope.

Section Scan.
Variable state : Type.
Variable step : state -> Z -> bool -> state -> Prop.
Variable done : state -> Prop.

Fixpoint all_scans (s:state) (trace:list Z) : Prop :=
  match trace with
  | [] => False
  | b :: bs =>
    (exists x again t, step s x again t) /\
    forall x again t, step s x again t ->
       x = b /\ if again then all_scans t bs else bs = [] /\ done t
  end.

Variable inv : nat -> state -> Prop.
Variable ram : memory.
Variable base : Z.
Variable size : nat.

Definition iteration_correct :=
  forall i s, (i <= size)%nat -> inv i s ->
    (exists x again t, step s x again t) /\
    forall x again t, step s x again t ->
      x = ram (base + Z.of_nat i) /\
      if x =? 0 then again = false /\ done t
      else again = true /\ inv (S i) t.

Theorem scan_total fuel n i s :
  iteration_correct -> inv i s -> (i+n = size)%nat ->
  count_to_zero ram (base + Z.of_nat i) fuel = Some n ->
  all_scans s (bytes ram (base + Z.of_nat i) (S n)).
Proof.
  intros Step. revert n i s. induction fuel as [|k IH]; intros n i s I Size Count;
    cbn [count_to_zero] in Count; try discriminate.
  destruct (Step i s ltac:(lia) I) as (Progress&All).
  destruct (ram (base + Z.of_nat i) =? 0) eqn:Test.
  - injection Count as <-. cbn [bytes]. constructor;[exact Progress|].
    intros x again t H. destruct (All _ _ _ H) as (->&K).
    rewrite Test in K. destruct K as (->&D). now repeat split.
  - destruct (count_to_zero ram (base + Z.of_nat i + 1) k) as [r|] eqn:Rest;
      cbn in Count;try discriminate.
    injection Count as <-. cbn [bytes]. constructor;[exact Progress|].
    intros x again t H. destruct (All _ _ _ H) as (->&K).
    rewrite Test in K. destruct K as (->&Next). split;[reflexivity|].
    replace (base + Z.of_nat i + 1) with (base + Z.of_nat (S i)) in * by lia.
    apply IH;[exact Next|lia|exact Rest].
Qed.
End Scan.
Print Assumptions scan_total.

Theorem diagnostic_scan state step done inv ram s :
  strings ram ->
  iteration_correct state step done inv ram message (List.length site) ->
  inv O s -> all_scans state step done s (site ++ [0])%list.
Proof.
  intros Strings Step Start.
  destruct (diagnostic_buffers ram Strings) as (_&Count&_).
  pose proof (scan_total state step done inv ram message (List.length site)
    128 (List.length site) O s Step Start eq_refl) as T.
  rewrite Z.add_0_r in T. specialize (T Count).
  change (all_scans state step done s (bytes ram message (List.length site_bytes))) in T.
  rewrite (bytes_agree _ _ _ (proj2 Strings)) in T.
  replace (site ++ [0])%list with (bytes image_ram message (List.length site_bytes)) by (vm_compute;reflexivity). exact T.
Qed.

Lemma reject_stuck state (step:state -> Z -> bool -> state -> Prop) done (s:state) trace :
  (forall x again t, ~ step s x again t) -> ~ all_scans state step done s trace.
Proof.
  intros Stuck H. destruct trace as [|b bs];[exact H|].
  destruct H as ((x&a&t&K)&_). exact (Stuck x a t K).
Qed.

Lemma reject_extra_iteration state (step:state -> Z -> bool -> state -> Prop) done (s:state) b x t :
  step s x true t -> ~ all_scans state step done s [b].
Proof. intros Bad (_&All). exact (proj2 (All x true t Bad)). Qed.
Print Assumptions diagnostic_scan.
Print Assumptions reject_stuck.
Print Assumptions reject_extra_iteration.
