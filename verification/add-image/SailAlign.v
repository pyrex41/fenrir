(* Compiler proof for the two stack frames of pair.fen. Use the same
   IsAligned and Align_bits as the pinned Sail memory operations. *)
Require Import Link Image Application FrameBytes.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmAdds SailArithmetic SailProgram SailSpill.
Import Defs.
Open Scope Z.

Lemma align_value (p:mword 64) k : 0 < k ->
  uint (Align_bits p k) = uint p / k * k.
Proof.
  intro K. pose proof (bv_unsigned_in_range 64 p) as R.
  rewrite <- word_unsigned in R.
  assert (A:(uint p <? 0) = false) by (apply Z.ltb_ge;lia).
  assert (B:(k <? 0) = false) by (apply Z.ltb_ge;lia).
  unfold Align_bits,Align_int,fdiv_int. rewrite A,B,Bool.andb_false_r.
  change (uint (Slice_int (Z.quot (uint p) k * k) 0 64) = uint p / k * k).
  rewrite Z.quot_div_nonneg by lia.
  unfold Slice_int. rewrite get_slice_int_eta.
  change (uint (autocast (T:=mword) (subrange_vec_dec
    (Z_to_bv 64 (uint p / k * k) : mword 64) (64-1) 0) : mword 64) = uint p / k * k).
  rewrite subrange_full_64,word_unsigned,Z_to_bv_unsigned.
  apply bv_wrap_small.
  pose proof (Z.div_mod (uint p) k ltac:(lia)) as D.
  pose proof (Z.mod_pos_bound (uint p) k K).
  pose proof (Z.div_pos (uint p) k ltac:(lia) K). nia.
Qed.

Lemma aligned_iff (p:mword 64) k : 0 < k ->
  (IsAligned__1 p k = true <-> uint p mod k = 0).
Proof.
  intro K. unfold IsAligned__1,eq_vec. rewrite MachineWord.MachineWord.eqb_true_iff.
  change (p = Align_bits p k <-> uint p mod k = 0).
  pose proof (Z.div_mod (uint p) k ltac:(lia)) as D.
  split.
  - intro H. apply (f_equal (@uint 64)) in H. rewrite align_value in H by assumption. nia.
  - intro H. apply bv_eq. rewrite <- !word_unsigned, align_value by assumption. nia.
Qed.
Print Assumptions align_value.
Print Assumptions aligned_iff.

Lemma stack_checks l x y : valid l x y ->
  let p := down (frame l) in
  IsAligned__1 (frame l) 16 = true /\ IsAligned__1 p 16 = true /\
  IsAligned__1 p 8 = true /\ IsAligned__1 (add_vec_int p 0) 8 = true /\
  IsAligned__1 (add_vec_int p 8) 8 = true /\
  IsAligned__1 (add_vec_int p 8) 16 <> true.
Proof.
  intros L p.
  destruct (frame_ok _ _ _ L) as (_&F).
  destruct (pointers _ _ _ L) as (P&A&B&C&_).
  fold p in P,A,B,C. rewrite P in A. repeat rewrite aligned_iff by lia.
  rewrite (word_unsigned p),P,(word_unsigned (add_vec_int p 0)),B,
    (word_unsigned (add_vec_int p 8)),C.
  assert (G:spill l mod 8 = 0).
  { apply Z.mod_divide; [lia|]. exists (2*(spill l / 16)).
    pose proof (Z.div_mod (spill l) 16 ltac:(lia)). lia. }
  rewrite (Zplus_mod (spill l) 8 8), (Zplus_mod (spill l) 8 16), A, G. repeat split;try assumption;discriminate.
Qed.
Print Assumptions stack_checks.
