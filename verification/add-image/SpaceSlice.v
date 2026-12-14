(* Local CMP, SUB, CCMP NE, CSET LS flag projection. The final RET
   encoding is checked here but the return transition is separate. *)
Require Import Link Call Loaded SpaceCover.
From Coq Require Import Lia.
Open Scope Z_scope.

Definition flags_ls x equal sub bound :=
  let z := x =? equal in
  let w := (x - sub) mod 2^32 in
  let '(carry,zero) := if z then (false,false)
                       else (bound <=? w, w =? bound) in
  if (negb carry || zero)%bool then 1 else 0.

Definition space_words words x :=
  match words with
  | [a;b;c;d;e] =>
      if ((Z.land a 0xffc003ff =? 0x7100001f) &&
          (Z.land b 0xffc003ff =? 0x51000000) &&
          (Z.land c 0xffe0ffff =? 0x7a401800) &&
          (d =? 0x1a9f87e0) && (e =? 0xd65f03c0))%bool
      then Some (flags_ls x (field a 1024 4096) (field b 1024 4096)
                            (field c 65536 32))
      else None
  | _ => None
  end.

Definition linked_space x :=
  match code 0x101960 5 with
  | Some words => space_words words x
  | None => None
  end.

Lemma classifier_fields x : linked_space x = Some (flags_ls x 32 9 4).
Proof.
  assert (F:code 0x101960 5 =
    Some [0x7100801f;0x51002400;0x7a441800;0x1a9f87e0;0xd65f03c0])
    by (vm_compute;reflexivity).
  unfold linked_space. rewrite F. reflexivity.
Qed.
Print Assumptions classifier_fields.

Lemma wrapped_shift x : 0 <= x < 2^32 ->
  (x-9) mod 2^32 = if x <? 9 then x-9+2^32 else x-9.
Proof.
  intro H. destruct (x <? 9) eqn:E.
  - apply Z.ltb_lt in E. symmetry. apply Z.mod_unique with (q := -1);lia.
  - apply Z.ltb_ge in E. apply Z.mod_small;lia.
Qed.
Print Assumptions wrapped_shift.

Theorem space_exact x : 0 <= x < 2^32 ->
  (linked_space x = Some 1 <-> space_cover x) /\
  (linked_space x = Some 0 <-> ~ space_cover x).
Proof.
  intro H. rewrite classifier_fields. unfold flags_ls,space_cover.
  rewrite wrapped_shift by exact H.
  repeat match goal with
  | |- context[?a =? ?b] => destruct (Z.eqb_spec a b)
  | |- context[?a <? ?b] => destruct (Z.ltb_spec a b)
  | |- context[?a <=? ?b] => destruct (Z.leb_spec a b)
  end; cbn; intuition (try discriminate;lia).
Qed.
Print Assumptions space_exact.

Lemma separator_selected : linked_space 32 = Some 1 /\ linked_space 14 = Some 0.
Proof. rewrite !classifier_fields. now split. Qed.
Print Assumptions separator_selected.

(* An extra point outside the discovery table evades every byte test. *)
Definition spurious_cover x := space_cover x \/ x = 256.
Lemma byte_tests_blind x : 0 <= x < 256 ->
  (spurious_cover x <-> space_cover x).
Proof. unfold spurious_cover. intuition lia. Qed.
Lemma reject_spurious :
  ~ (forall x, 0 <= x < 2^32 -> (linked_space x = Some 1 <-> spurious_cover x)).
Proof.
  intro H. specialize (H 256 ltac:(lia)).
  assert (F:linked_space 256 = Some 1) by (apply H;right;reflexivity).
  rewrite classifier_fields in F. discriminate.
Qed.
Print Assumptions byte_tests_blind.
Print Assumptions reject_spurious.
