Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmAdds.
From stdpp.bitvector Require Import definitions tactics.
Require CheckedAdd AddFlag.
Import Defs.
Open Scope Z.

Lemma signed_range (x:mword 64) : CheckedAdd.I64 (sint x).
Proof.
  pose proof (bv_signed_in_range 64 x ltac:(discriminate)) as H.
  change (-9223372036854775808 <= bv_signed (n:=64) x < 9223372036854775808) in H.
  change (-9223372036854775808 <= bv_signed (n:=64) x <= 9223372036854775807).
  lia.
Qed.

Lemma word_unsigned (x : mword 64) : uint x = bv_unsigned x.
Proof.
  unfold uint, MachineWord.MachineWord.word_to_N, get_word.
  rewrite Z2N.id; [reflexivity|]. apply (bv_unsigned_in_range 64 x).
Qed.

Lemma signed_sum (x y:mword 64) :
  sint (adds_sum x y) = AddFlag.low_signed (sint x + sint y).
Proof.
  assert (H : adds_sum x y = bv_add x y).
  { apply bv_eq. rewrite <- word_unsigned, chez_0014_sum, !word_unsigned. reflexivity. }
  rewrite H. change (bv_signed (bv_add x y) = bv_swrap 64 (bv_signed x + bv_signed y)).
  apply bv_add_signed.
Qed.

Lemma last_bit (n:bv 3) (v:bv 1) : bv_extract 0 1 (bv_concat 4 n v) = v.
Proof.
  apply bv_extract_concat_here; reflexivity.
Qed.

Lemma concat_low (hi:mword 3) (lo:mword 1) :
  bv_extract 0 1 (concat_vec hi lo) = lo.
Proof. exact (last_bit hi lo). Qed.

Theorem sail_overflow (x y:mword 64) p :
  ProcState_V (ps_NZCV x y p) =
  (if AddFlag.overflow_bit (sint x) (sint y) then 'b"1" else 'b"0" : mword 1).
Proof.
  assert (V : ProcState_V (ps_NZCV x y p) = bv_extract 0 1 (adds_nzcv x y)) by (destruct p; reflexivity).
  rewrite V.
  unfold adds_nzcv, AddWithCarry. cbn [snd].
  rewrite concat_low.
  change ((if Z.eqb (sint (adds_sum x y)) (sint x + sint y + 0)
           then 'b"0" else 'b"1" : mword 1) = (if AddFlag.overflow_bit (sint x) (sint y) then 'b"1" else 'b"0" : mword 1)).
  rewrite Z.add_0_r, signed_sum.
  destruct (AddFlag.flag_correct _ _ (signed_range x) (signed_range y)) as [F S].
  destruct (AddFlag.overflow_bit (sint x) (sint y)).
  - destruct (Z.eqb_spec (AddFlag.low_signed (sint x + sint y)) (sint x + sint y)) as [E|E].
    + exfalso. apply F; [reflexivity|]. rewrite <- E, <- signed_sum. apply signed_range.
    + reflexivity.
  - rewrite (S eq_refl), Z.eqb_refl. reflexivity.
Qed.
Print Assumptions signed_sum.
Print Assumptions sail_overflow.
