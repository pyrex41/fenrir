Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions tactics.
Require Import armv9_types armv9 SailTransfer.
Import Defs.
Open Scope Z.

Definition joined_data (be:bool) (x y:mword 64) : mword 128 :=
  autocast (T:=mword)
    (if be then (autocast (T:=mword) (concat_vec x y) : mword 128)
           else (autocast (T:=mword) (concat_vec y x) : mword 128)).

Lemma high (x y:bv 64) : bv_extract 64 64 (bv_concat 128 x y) = x.
Proof.
  rewrite bv_extract_concat_later by lia.
  apply bv_eq. rewrite bv_extract_unsigned.
  change (bv_wrap 64 (Z.shiftr (bv_unsigned x) 0) = bv_unsigned x).
  rewrite Z.shiftr_0_r. apply bv_wrap_small. apply bv_unsigned_in_range.
Qed.

Lemma low (x y:bv 64) : bv_extract 0 64 (bv_concat 128 x y) = y.
Proof. apply bv_extract_concat_here; reflexivity. Qed.

Theorem packed_round_trip be x y :
  split_data be (joined_data be x y) = (x,y).
Proof.
  destruct be; unfold split_data,joined_data; f_equal.
  - exact (high x y).
  - exact (low x y).
  - exact (low y x).
  - exact (high y x).
Qed.

Theorem endian_mismatch be x y :
  split_data (negb be) (joined_data be x y) = (y,x).
Proof.
  destruct be; unfold split_data,joined_data; f_equal.
  - exact (low x y).
  - exact (high x y).
  - exact (high y x).
  - exact (low y x).
Qed.
Print Assumptions packed_round_trip.
Print Assumptions endian_mismatch.

Lemma packing_value (x y:bv 64) :
  bv_unsigned (bv_concat 128 y x) = bv_unsigned x + 18446744073709551616 * bv_unsigned y.
Proof.
  pose (z:=bv_concat 128 y x).
  pose proof (f_equal (@bv_unsigned 64) (low y x)) as L.
  pose proof (f_equal (@bv_unsigned 64) (high y x)) as H.
  fold z in L,H. rewrite bv_extract_unsigned in L,H.
  change (bv_wrap 64 (Z.shiftr (bv_unsigned z) 0) = bv_unsigned x) in L.
  rewrite Z.shiftr_0_r in L.
  change (bv_unsigned z mod 18446744073709551616 = bv_unsigned x) in L.
  rewrite Z.shiftr_div_pow2 in H by lia.
  rewrite bv_wrap_small in H.
  - change (bv_unsigned z / 18446744073709551616 = bv_unsigned y) in H.
    fold z. pose proof (Z.div_mod (bv_unsigned z) 18446744073709551616 ltac:(lia)). lia.
  - pose proof (bv_unsigned_in_range 128 z) as B.
    change (0 <= bv_unsigned z < 340282366920938463463374607431768211456) in B.
    change (0 <= bv_unsigned z / 18446744073709551616 < 18446744073709551616).
    split; [apply Z.div_pos;lia|apply Z.div_lt_upper_bound;lia].
Qed.

Theorem pair_bytes (x y:mword 64) :
  bv_unsigned (joined_data false x y) =
  bv_unsigned x + 18446744073709551616 * bv_unsigned y.
Proof. exact (packing_value x y). Qed.
Print Assumptions pair_bytes.

Theorem packing_used p d x y :
  store_pair p d x y =
  (HaveLSE2Ext tt >>= fun pair =>
   if pair then
     undefined_bitvector 128 >>= fun _ =>
     BigEndian (AccessDescriptor_acctype d) >>= fun be =>
     Mem_set__1 p 16 d true (joined_data be x y)
   else
     Mem_set (add_vec_int p 0) 8 d (autocast (T:=mword) x) >>
     Mem_set (add_vec_int p 8) 8 d (autocast (T:=mword) y)).
Proof. reflexivity. Qed.
Print Assumptions packing_used.
