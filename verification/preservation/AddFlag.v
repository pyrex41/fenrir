(* Mathematical refinement target for ADDS and B.VC. This lemma reasons
   about the low word and sign bits, without postulating a verified ISA. *)
Require Import Link CheckedAdd.
Open Scope Z_scope.
Definition half : Z := 9223372036854775808.
Definition modulus : Z := 18446744073709551616.
Definition low_signed z := (z + half) mod modulus - half.
Definition overflow_bit x y :=
  let sx := x <? 0 in
  let sy := y <? 0 in
  let sr := low_signed (x+y) <? 0 in
  (Bool.eqb sx sy && negb (Bool.eqb sx sr))%bool.

Lemma residue z q r :
  I64 r -> z = modulus*q + r -> low_signed z = r.
Proof.
  unfold low_signed, I64, modulus, half. intros R E.
  replace ((z+9223372036854775808) mod 18446744073709551616)
      with (r+9223372036854775808); [lia|].
  apply Z.mod_unique_pos with (q:=q); lia.
Qed.

Lemma word_cases x y : I64 x -> I64 y ->
  (x+y < -half /\ low_signed (x+y) = x+y+modulus) \/
  (I64 (x+y) /\ low_signed (x+y) = x+y) \/
  (half <= x+y /\ low_signed (x+y) = x+y-modulus).
Proof.
  intros X Y. destruct (Z_lt_ge_dec (x+y) (-half)) as [L|L].
  - left. split; [exact L|]. apply (residue _ (-1)); unfold I64,half,modulus in *;lia.
  - right. destruct (Z_lt_ge_dec (x+y) half) as [G|G].
    + left. split; [|apply (residue _ 0)];unfold I64,half,modulus in *;lia.
    + right. split; [|apply (residue _ 1)];unfold I64,half,modulus in *;lia.
Qed.

Theorem flag_correct x y : I64 x -> I64 y ->
  (overflow_bit x y = true <-> ~ I64 (x+y)) /\
  (overflow_bit x y = false -> low_signed (x+y) = x+y).
Proof.
  intros X Y. pose proof (word_cases _ _ X Y) as W.
  unfold overflow_bit. destruct (x <? 0) eqn:A, (y <? 0) eqn:B, (low_signed (x+y) <? 0) eqn:C;
    apply Z.ltb_lt in A || apply Z.ltb_ge in A;
    apply Z.ltb_lt in B || apply Z.ltb_ge in B;
    apply Z.ltb_lt in C || apply Z.ltb_ge in C;
    cbn [Bool.eqb andb negb]; unfold I64,half,modulus in *; intuition (try discriminate;lia).
Qed.

Theorem checked_word_run P W respond tick (w:W) a b x y :
  stack_limit P = None -> represents a x -> represents b y ->
  exists n v, krun P W respond tick n
    (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
    VDone [] (Normal v) /\
    if overflow_bit x y then v = overflow else
    exists str, represents str (low_signed (x+y)) /\ v = success str.
Proof.
  intros Stack X Y.
  destruct (checked_add_run P Stack W respond tick w a b x y X Y) as [n [v [C R]]].
  exists n,v. split; [exact R|].
  destruct (flag_correct x y (proj1 X) (proj1 Y)) as [F L].
  destruct (overflow_bit x y).
  - apply (overflow_iff _ _ C),F;reflexivity.
  - rewrite (L eq_refl). destruct C as [[_ Ok]|[Bad _]]; [exact Ok|].
    apply F in Bad. discriminate.
Qed.
Print Assumptions checked_word_run.
