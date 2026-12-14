(* Positional digit decomposition suggested by PaperLib's Digits module.
   Fenrir counts output positions from the left and extracts from the right. *)
Require Import Link CheckedAdd AddFlag Call Request.
Open Scope Z_scope.
Definition output_digit u j := 48 + (u / 2^Z.of_nat j) mod 2.

Lemma output_digit_next u j :
  output_digit (u/2) j = output_digit u (S j).
Proof.
  unfold output_digit. rewrite Nat2Z.inj_succ,Z.pow_succ_r by lia.
  rewrite Z.div_div by (try lia;apply Z.pow_pos_nonneg;lia). reflexivity.
Qed.
Print Assumptions output_digit_next.

Lemma encode_position width u j :
  (j < width)%nat ->
  List.nth (width - S j) (encode width u) 0 = output_digit u j.
Proof.
  revert width u. induction j as [|j IH]; intros [|n] u L;try lia.
  - cbn [encode]. replace (S n - 1)%nat with n by lia.
    rewrite List.app_nth2 by (rewrite encode_length;lia).
    rewrite encode_length,Nat.sub_diag. unfold output_digit.
    change (2^Z.of_nat 0) with 1. rewrite Z.div_1_r. reflexivity.
  - cbn [encode]. rewrite List.app_nth1 by (rewrite encode_length;lia).
    rewrite <- output_digit_next. apply IH. lia.
Qed.
Print Assumptions encode_position.

Lemma output_extraction u j :
  let q := u / 2^Z.of_nat j in
  48 + Z.land q 1 = output_digit u j /\
  Z.shiftr q 1 = u / 2^Z.of_nat (S j).
Proof.
  intro q. split.
  - change (Z.land q 1) with (Z.land q (Z.ones 1)).
    rewrite Z.land_ones by lia. reflexivity.
  - unfold q. rewrite Z.shiftr_div_pow2,Nat2Z.inj_succ,Z.pow_succ_r by lia.
    rewrite Z.div_div by (try lia;apply Z.pow_pos_nonneg;lia).
    change (2^1) with 2. rewrite Z.mul_comm. reflexivity.
Qed.
Print Assumptions output_extraction.
