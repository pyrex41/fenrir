From Coq Require Import ZArith.
Require Import Pair.
Open Scope Z_scope.

Theorem generic : forall base a b n, a <> b -> a <> base -> safe_same base a b n.
Proof.
  intros base a b n diff sep m r lo hi low high.
  exists (put (put r a lo) b hi). split.
  eapply two.
    eapply one.
      reflexivity.
      exact low.
    eapply one.
      eapply unchanged.
        exact sep.
        reflexivity.
      exact high.
  eapply paired.
    exact diff.
    reflexivity.
    exact low.
    exact high.
Qed.
Print Assumptions generic.

Theorem site_0 : certified 0xf9400402 0xf9400803 0xa9408c02.
Proof.
  exists 0, 2, 3, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_0.

Theorem site_1 : certified 0xf9400480 0xf9400885 0xa9409480.
Proof.
  exists 4, 0, 5, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_1.

Theorem site_2 : certified 0xf9400404 0xf9400807 0xa9409c04.
Proof.
  exists 0, 4, 7, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_2.

Theorem site_3 : certified 0xf94004e0 0xf94008e9 0xa940a4e0.
Proof.
  exists 7, 0, 9, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_3.

Theorem site_4 : certified 0xf9400406 0xf9400807 0xa9409c06.
Proof.
  exists 0, 6, 7, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_4.

Theorem site_5 : certified 0xf9400401 0xf9400802 0xa9408801.
Proof.
  exists 0, 1, 2, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_5.

Theorem site_6 : certified 0xf9400402 0xf9400803 0xa9408c02.
Proof.
  exists 0, 2, 3, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_6.

Theorem site_7 : certified 0xf9400480 0xf9400885 0xa9409480.
Proof.
  exists 4, 0, 5, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_7.

Theorem site_8 : certified 0xf9400406 0xf9400807 0xa9409c06.
Proof.
  exists 0, 6, 7, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_8.

Theorem site_9 : certified 0xf94004e9 0xf94008ea 0xa940a8e9.
Proof.
  exists 7, 9, 10, 8. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_9.
