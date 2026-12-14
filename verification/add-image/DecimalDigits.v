(* Arithmetic interface for a canonical base-10 representation.  Digits are
   little-endian, so the formatter can consume the low remainder first. *)
Require Import Link CheckedAdd AddFlag.
Open Scope Z_scope.

Definition decimal_digit (n : Z) : Z := n mod 10.
Definition decimal_quotient (n : Z) : Z := n / 10.

Fixpoint decimal_digits (fuel : nat) (n : Z) : list Z :=
  match fuel with
  | O => []
  | S k => if n =? 0 then []
           else decimal_digit n :: decimal_digits k (decimal_quotient n)
  end.

Definition signed_magnitude (z : Z) : Z := if z <? 0 then -z else z.
Definition canonical_sign (z : Z) : Z := if z <? 0 then -1 else 1.

Lemma decimal_digit_range n : 0 <= n -> 0 <= decimal_digit n < 10.
Proof.
  intro N. unfold decimal_digit. apply Z.mod_pos_bound; lia.
Qed.

Lemma decimal_quotient_nonnegative n : 0 <= n -> 0 <= decimal_quotient n.
Proof. intro N. unfold decimal_quotient. apply Z.div_pos; lia. Qed.

Lemma decimal_quotient_lt n : 10 <= n -> decimal_quotient n < n.
Proof. intro N. unfold decimal_quotient. apply Z.div_lt; lia. Qed.

Lemma decimal_step n : 0 <= n ->
  n = 10 * decimal_quotient n + decimal_digit n.
Proof.
  intro N. unfold decimal_quotient,decimal_digit.
  pose proof (Z.div_mod n 10 ltac:(lia)). lia.
Qed.

Lemma signed_magnitude_nonnegative z : 0 <= signed_magnitude z.
Proof.
  unfold signed_magnitude. destruct (z <? 0)%bool eqn:E;
    [apply Z.ltb_lt in E|apply Z.ltb_ge in E]; lia.
Qed.

Lemma signed_magnitude_sign z :
  canonical_sign z * signed_magnitude z = z.
Proof.
  unfold canonical_sign,signed_magnitude.
  destruct (z <? 0)%bool eqn:E; [apply Z.ltb_lt in E|apply Z.ltb_ge in E]; lia.
Qed.

Lemma signed_magnitude_zero : signed_magnitude 0 = 0 /\ canonical_sign 0 = 1.
Proof. unfold signed_magnitude,canonical_sign. split; reflexivity. Qed.

Lemma i64_magnitude_bound z : I64 z -> signed_magnitude z <= 9223372036854775808.
Proof.
  intro Z. unfold signed_magnitude. destruct (z <? 0)%bool eqn:E;
    [apply Z.ltb_lt in E|apply Z.ltb_ge in E]; unfold I64 in Z; lia.
Qed.

Lemma decimal_digits_zero fuel : decimal_digits fuel 0 = [].
Proof. destruct fuel; reflexivity. Qed.

Print Assumptions decimal_step.
Print Assumptions signed_magnitude_sign.
Print Assumptions i64_magnitude_bound.

Fixpoint value10 (ds:list Z) : Z :=
  match ds with
  | [] => 0
  | d::rest => d + 10 * value10 rest
  end.

Fixpoint capacity (k:nat) : Z :=
  match k with O => 1 | S j => 10 * capacity j end.

Lemma digits_exact k n : 0 <= n < capacity k ->
  value10 (decimal_digits k n) = n /\
  (List.length (decimal_digits k n) <= k)%nat /\
  Forall (fun d => 0 <= d < 10) (decimal_digits k n).
Proof.
  revert n. induction k as [|k IH]; intros n H.
  - cbn [capacity] in H. assert (n = 0) by lia. subst.
    split; [reflexivity|]. split; constructor.
  - cbn [capacity] in H. cbn [decimal_digits].
    destruct (n =? 0) eqn:E.
    + apply Z.eqb_eq in E. subst. split; [reflexivity|].
      split; [apply Nat.le_0_l|constructor].
    + pose proof (decimal_step n ltac:(lia)) as Step.
      pose proof (decimal_digit_range n ltac:(lia)) as Range.
      destruct (IH (decimal_quotient n) ltac:(lia)) as (V&L&D).
      cbn [value10 List.length]. rewrite V.
      split; [lia|]. split; [lia|constructor; assumption].
Qed.

Definition magnitude_digits z :=
  if z =? 0 then [0] else decimal_digits 19 (signed_magnitude z).

Definition decimal_output z :=
  ((if z <? 0 then [45] else []) ++
    map (fun d => 48 + d) (rev (magnitude_digits z)))%list.

Theorem signed_digits_exact z : I64 z ->
  canonical_sign z * value10 (magnitude_digits z) = z /\
  (List.length (decimal_output z) <= 20)%nat.
Proof.
  intro H. pose proof (i64_magnitude_bound z H) as B.
  pose proof (signed_magnitude_nonnegative z) as N.
  assert (R : 0 <= signed_magnitude z < capacity 19).
  { change (0 <= signed_magnitude z < 10000000000000000000). lia. }
  destruct (digits_exact _ _ R) as (V&L&D).
  unfold decimal_output, magnitude_digits. rewrite app_length, map_length, rev_length.
  destruct (z =? 0) eqn:E.
  - apply Z.eqb_eq in E. subst. split; [reflexivity|cbn;lia].
  - rewrite V. split; [apply signed_magnitude_sign|].
    destruct (z <? 0); cbn [List.length]; lia.
Qed.
Print Assumptions signed_digits_exact.

(* Model the pre-decrement stores. The first iteration is unconditional,
   even when the magnitude is zero. None denotes exhausting the bound. *)
Fixpoint store_digits (fuel:nat) (n:Z) (suffix:list Z) : option (list Z) :=
  match fuel with
  | O => None
  | S k =>
    let q := n / 10 in
    let buf := (48 + (n - q * 10)) :: suffix in
    if q =? 0 then Some buf else store_digits k q buf
  end.

Lemma store_positive k n suffix : 0 < n < capacity k ->
  store_digits k n suffix =
    Some (map (fun d => 48+d) (rev (decimal_digits k n)) ++ suffix)%list.
Proof.
  revert n suffix. induction k as [|k IH]; intros n suffix H.
  - cbn [capacity] in H. lia.
  - cbn [capacity] in H.
    pose proof (decimal_digit_range n ltac:(lia)) as D.
    pose proof (decimal_step n ltac:(lia)) as S.
    unfold decimal_quotient in S.
    assert (R : n - n / 10 * 10 = decimal_digit n) by lia.
    assert (NZ : (n =? 0) = false) by (apply Z.eqb_neq; lia).
    cbn [store_digits decimal_digits]. rewrite NZ,R.
    cbn [rev]. rewrite map_app, <- app_assoc.
    unfold decimal_quotient. destruct (n / 10 =? 0) eqn:E.
    + apply Z.eqb_eq in E. rewrite E,decimal_digits_zero. reflexivity.
    + apply Z.eqb_neq in E. apply IH. lia.
Qed.

Definition format_signed z :=
  match store_digits 19 (signed_magnitude z) [] with
  | Some bs => Some (if z <? 0 then 45::bs else bs)
  | None => None
  end.

Theorem format_signed_exact z : I64 z ->
  format_signed z = Some (decimal_output z).
Proof.
  intro H. unfold format_signed, decimal_output, magnitude_digits.
  destruct (z =? 0) eqn:E.
  - apply Z.eqb_eq in E. subst. reflexivity.
  - apply Z.eqb_neq in E.
    assert (B : 0 < signed_magnitude z < capacity 19).
    { change (0 < signed_magnitude z < 10000000000000000000).
      unfold signed_magnitude, I64 in *. destruct (z <? 0) eqn:L;
        [apply Z.ltb_lt in L|apply Z.ltb_ge in L]; lia. }
    rewrite (store_positive _ _ _ B), app_nil_r.
    destruct (z <? 0); reflexivity.
Qed.
Print Assumptions format_signed_exact.
