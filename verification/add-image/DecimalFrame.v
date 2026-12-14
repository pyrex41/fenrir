(* A byte-store refinement of the backwards list accumulator. *)
Require Import Link CheckedAdd FrameBytes DecimalDigits.
Open Scope Z_scope.

Definition suffix_frame (initial ram:memory) endp cursor (bs:list Z) :=
  cursor + Z.of_nat (List.length bs) = endp /\
  (forall i, (i < List.length bs)%nat ->
    ram (cursor + Z.of_nat i) = List.nth i bs 0) /\
  (forall p, p < cursor \/ endp <= p -> ram p = initial p).

Lemma prepend_byte initial ram endp cursor bs b :
  0 <= b < 256 ->
  suffix_frame initial ram endp cursor bs ->
  suffix_frame initial (store 1 ram (cursor-1) b) endp (cursor-1) (b::bs).
Proof.
  intros Range (Size&Data&Frame). cbn [store]. unfold suffix_frame, replace_byte.
  rewrite Z.mod_small by exact Range. cbn [List.length].
  split; [lia|]. split.
  - intros [|i] Bound; cbn [List.nth].
    + rewrite Z.add_0_r, Z.eqb_refl. reflexivity.
    + destruct (Z.eqb_spec (cursor-1+Z.of_nat (S i)) (cursor-1)); [lia|].
      replace (cursor-1+Z.of_nat (S i)) with (cursor+Z.of_nat i) by lia.
      apply Data. lia.
  - intros p H. destruct (Z.eqb_spec p (cursor-1)); [lia|]. apply Frame. lia.
Qed.

Fixpoint digit_writes fuel n cursor (ram:memory) : option (Z * memory) :=
  match fuel with
  | O => None
  | S k =>
    let q := n / 10 in
    let next := store 1 ram (cursor-1) (48 + (n-q*10)) in
    if q =? 0 then Some (cursor-1,next) else digit_writes k q (cursor-1) next
  end.

Theorem writes_match fuel n initial ram endp cursor suffix bs :
  suffix_frame initial ram endp cursor suffix ->
  store_digits fuel n suffix = Some bs ->
  exists p final, digit_writes fuel n cursor ram = Some (p,final) /\
    suffix_frame initial final endp p bs.
Proof.
  revert n ram cursor suffix. induction fuel as [|k IH]; intros n ram cursor suffix H Run.
  - discriminate.
  - cbn [store_digits] in Run. cbn [digit_writes].
    pose proof (Z.div_mod n 10 ltac:(lia)).
    pose proof (Z.mod_pos_bound n 10 ltac:(lia)).
    pose proof (prepend_byte _ _ _ _ _ (48+(n-n/10*10)) ltac:(lia) H) as Step.
    destruct (n / 10 =? 0).
    + inversion Run; subst. eexists _,_. split; [reflexivity|exact Step].
    + eapply IH; [exact Step|exact Run].
Qed.

Definition signed_writes z endp ram :=
  match digit_writes 19 (signed_magnitude z) endp ram with
  | Some (p,m) => Some (if z <? 0 then (p-1,store 1 m (p-1) 45) else (p,m))
  | None => None
  end.

Theorem signed_frame z endp ram : I64 z ->
  exists p final, signed_writes z endp ram = Some (p,final) /\
    endp-20 <= p /\ suffix_frame ram final endp p (decimal_output z).
Proof.
  intro Zr. pose proof (format_signed_exact z Zr) as Run.
  pose proof (proj2 (signed_digits_exact z Zr)) as Bound.
  unfold format_signed in Run. unfold signed_writes.
  destruct (store_digits 19 (signed_magnitude z) []) as [bs|] eqn:D; [|discriminate].
  assert (Empty:suffix_frame ram ram endp endp []).
  { unfold suffix_frame. cbn. split; [lia|]. split; intros; [lia|reflexivity]. }
  destruct (writes_match _ _ _ _ _ _ _ _ Empty D) as (p&m&W&H). rewrite W.
  destruct (z <? 0); injection Run as Eq; rewrite <- Eq in Bound |- *.
  - pose proof (prepend_byte _ _ _ _ _ 45 ltac:(lia) H) as Post.
    exists (p-1), (store 1 m (p-1) 45). split; [reflexivity|].
    split; [pose proof (proj1 Post);lia|exact Post].
  - exists p,m. split; [reflexivity|]. split; [pose proof (proj1 H);lia|exact H].
Qed.
Print Assumptions signed_frame.
