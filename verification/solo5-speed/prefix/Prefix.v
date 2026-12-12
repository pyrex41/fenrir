(* Local refinement of the guarded prefix algorithm. The source and target
   operate on immutable lists representing the two valid remaining slices.
   Neither heap layout nor instruction encoding is axiomatized here. *)
From Coq Require Import List ZArith Lia Bool.
Import ListNotations.
Open Scope Z_scope.

Definition half := 9223372036854775808.
Definition word := 18446744073709551616.
Definition signed x := -half <= x < half.

Theorem index_guard i len : signed i -> 0 <= len < half ->
  (i mod word <= len <-> 0 <= i <= len).
Proof.
  unfold signed, word, half. intros I L.
  destruct (Z_lt_ge_dec i 0).
  - replace (i mod 18446744073709551616) with (i+18446744073709551616).
    + lia.
    + apply Z.mod_unique_pos with (q:= -1). all: lia.
  - rewrite Z.mod_small by lia. lia.
Qed.

Theorem increment i len : 0 <= i < len -> len < half ->
  signed (i+1) /\ len-(i+1) = (len-i)-1 /\ 0 <= len-(i+1) < len-i.
Proof. unfold signed, half. lia. Qed.

Definition fold_source x := if x <? 65 then x else if x <=? 90 then x+32 else x.
Definition fold_word modulus x :=
  if ((x-65) mod modulus <=? 25) then x+32 else x.

Lemma window modulus x : 25-modulus < x-65 < modulus ->
  fold_word modulus x = fold_source x.
Proof.
  unfold fold_word, fold_source. intro H.
  destruct (x <? 65) eqn:L.
  - apply Z.ltb_lt in L.
    replace ((x-65) mod modulus) with (x-65+modulus).
    + destruct (x-65+modulus <=? 25) eqn:A; [apply Z.leb_le in A; lia|reflexivity].
    + apply Z.mod_unique_pos with (q:= -1). all: lia.
  - apply Z.ltb_ge in L. rewrite Z.mod_small by lia.
    destruct (x-65 <=? 25) eqn:A, (x <=? 90) eqn:B;
      try reflexivity; apply Z.leb_le in A || apply Z.leb_gt in A;
      apply Z.leb_le in B || apply Z.leb_gt in B; lia.
Qed.

Theorem scalar_fold x : signed x ->
  fold_word word x = fold_source x /\ signed (fold_source x).
Proof.
  unfold signed, half, word. intro X. split.
  - apply window. lia.
  - unfold fold_source. destruct (x <? 65) eqn:L; [lia|].
    destruct (x <=? 90) eqn:H; [apply Z.leb_le in H|]; lia.
Qed.

Definition source_char (fold:bool) x := if fold then fold_source x else x.
Definition byte_char (fold:bool) x := if fold then fold_word 4294967296 x else x.
Fixpoint compare_suffix (convert:Z -> Z) (buf pattern:list Z) : bool :=
  match pattern,buf with
  | [],_ => true
  | _::_,[] => false
  | y::ys,x::xs => (convert x =? y) && compare_suffix convert xs ys
  end.

Definition guarded fold (buf pattern:list Z) :=
  if Nat.ltb (length buf) (length pattern) then false
  else compare_suffix (byte_char fold) buf pattern.

Theorem prefix_refines fold buf pattern :
  Forall (fun x => 0 <= x <= 255) buf ->
  guarded fold buf pattern = compare_suffix (source_char fold) buf pattern.
Proof.
  unfold guarded. revert buf. induction pattern as [|y ys IH]; intros buf Bytes.
  - destruct buf; reflexivity.
  - destruct buf as [|x xs]; [reflexivity|].
    inversion Bytes as [|? ? X XS]; subst.
    specialize (IH xs XS).
    assert (E : byte_char fold x = source_char fold x).
    { destruct fold; [apply window; lia|reflexivity]. }
    change ((if Nat.ltb (length xs) (length ys) then false
             else (byte_char fold x =? y) && compare_suffix (byte_char fold) xs ys)
            = ((source_char fold x =? y) && compare_suffix (source_char fold) xs ys)).
    rewrite E, <- IH.
    destruct (Nat.ltb (length xs) (length ys)); [symmetry; apply andb_false_r|reflexivity].
Qed.

Print Assumptions index_guard.
Print Assumptions increment.
Print Assumptions scalar_fold.
Print Assumptions prefix_refines.
