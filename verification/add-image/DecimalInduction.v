(* A do-while loop. Branch selection is read from the successor state.
   The relation step itself does not receive the expected branch. *)
Require Import Link DecimalDigits.
Open Scope Z_scope.

Section Loop.
Variable state : Type.
Variable step : state -> state -> Prop.
Variable again : state -> bool.
Variable post : state -> Prop.

Inductive terminates : state -> Prop :=
| iteration s :
    (exists t, step s t) ->
    (forall t, step s t -> (again t = true -> terminates t) /\ (again t = false -> post t)) ->
    terminates s.

Variable invariant : Z -> list Z -> state -> Prop.
Variable finished : list Z -> state -> Prop.

Hypothesis one_digit : forall n bs s,
  0 <= n -> (List.length bs < 19)%nat -> invariant n bs s ->
  (exists t, step s t) /\
  forall t, step s t ->
    let q := n / 10 in
    let next := (48 + n mod 10)::bs in
    if q =? 0 then again t = false /\ finished next t
    else again t = true /\ invariant q next t.

Lemma decimal_induction k n bs s result :
  (List.length bs + k <= 19)%nat -> 0 <= n ->
  store_digits k n bs = Some result ->
  invariant n bs s -> (forall t, finished result t -> post t) ->
  terminates s.
Proof.
  revert n bs s. induction k as [|k IH]; intros n bs s L N Digits Inv End.
  - discriminate.
  - destruct (one_digit n bs s N ltac:(lia) Inv) as (Progress&All).
    apply iteration; [exact Progress|]. intros t Run.
    specialize (All t Run). cbv zeta in All.
    cbn [store_digits] in Digits.
    replace (n - n / 10 * 10) with (n mod 10) in Digits
      by (pose proof (Z.div_mod n 10 ltac:(lia)); lia).
    destruct (n / 10 =? 0).
    + injection Digits as Eq. subst result. destruct All as (Stop&Final).
      rewrite Stop. split; [discriminate|intro;apply End;exact Final].
    + destruct All as (More&Next). rewrite More. split; [intro|discriminate].
      apply (IH (n/10) ((48+n mod 10)::bs) t); try assumption.
      * cbn [List.length]. lia.
      * apply Z.div_pos; lia.
Qed.
End Loop.
Print Assumptions decimal_induction.
