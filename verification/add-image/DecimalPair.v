Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalQuotient DecimalRemainder.

Lemma slice64 n : low_word n = Z_to_bv 64 n.
Proof.
  unfold low_word. rewrite (autocast_eq _ eq_refl).
  change (get_slice_int 64 n 0 = Z_to_bv 64 n).
  replace (get_slice_int 64 n 0) with (get_slice_int' 64 n 0)
    by (destruct n; reflexivity).
  change ((autocast (subrange_vec_dec (Z_to_bv 64 n : mword 64) (64 - 1) 0) : mword 64)
    = Z_to_bv 64 n).
  apply subrange_full_64.
Qed.

Lemma low_small n : 0 <= n < 2^64 -> uint (low_word n) = n.
Proof.
  intro B. rewrite slice64,word_unsigned.
  change (bv_wrap 64 n = n). apply bv_wrap_small. exact B.
Qed.

Definition divide_pair rs last :=
  exists q next r,
    sexec (reset rs) (__DecodeA64 0x102a64 (decimal_word 27)) q tt /\
    advance q next /\
    sexec (reset next) (__DecodeA64 0x102a68 (decimal_word 28)) r tt /\
    advance r last.

Definition pair_result rs := pc_next (subtracted (pc_next (divided rs))).

Lemma divide_pair_iff rs last :
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup __BranchTaken rs = false ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (divide_pair rs last <-> last = pair_result rs).
Proof.
  intros E B T.
  assert (A : forall next, advance (divided rs) next <-> next = pc_next (divided rs)).
  { intro next. rewrite advance_iff; unfold pc_after,divided,reset;
      simplify_regs; rewrite ?B; auto. }
  assert (C : forall final, advance (subtracted (pc_next (divided rs))) final <->
    final = pair_result rs).
  { intro final. rewrite advance_iff; unfold pc_after,pair_result,subtracted,pc_next,divided,reset;
      simplify_regs; rewrite ?B; auto. }
  split.
  - intros (q&next&r&Q&N&R&F).
    apply (quotient_step _ _ _ T) in Q. subst q. apply A in N. subst next.
    apply remainder_step in R. subst r. now apply C.
  - intro H. exists (divided rs), (pc_next (divided rs)), (subtracted (pc_next (divided rs))).
    split; [apply (quotient_step _ _ _ T); reflexivity|].
    split; [apply A;reflexivity|]. split; [apply remainder_step;reflexivity|].
    now apply C.
Qed.

Theorem divide_pair_values rs last :
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup __BranchTaken rs = false ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  divide_pair rs last ->
  let u := uint (register_lookup R2 rs) in
  uint (register_lookup R3 last) = u / 10 /\
  uint (register_lookup R1 last) = u mod 10.
Proof.
  intros E B T Run u. apply (divide_pair_iff _ _ E B T) in Run. subst last.
  assert (Range : 0 <= u < 2^64).
  { unfold u. rewrite word_unsigned. exact (bv_unsigned_in_range 64 _). }
  pose proof (Z.div_mod u 10 ltac:(lia)) as D.
  pose proof (Z.mod_pos_bound u 10 ltac:(lia)) as M.
  assert (Q : uint (quotient_bits u) = u / 10).
  { change (uint (low_word (u/10)) = u/10). apply low_small. lia. }
  unfold pair_result,subtracted,pc_next,divided,reset. simplify_regs.
  rewrite T. fold u. rewrite Q.
  change (u / 10 = u / 10 /\ uint (low_word (u - u/10*10)) = u mod 10).
  split; [reflexivity|]. rewrite low_small by lia. lia.
Qed.
Print Assumptions divide_pair_iff.
Print Assumptions divide_pair_values.
