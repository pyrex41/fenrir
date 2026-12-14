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
Require Import FormatBranch CountMath SiteWalk SiteReady.

Require Import DecimalSignBit DecimalSignBranch DecimalPrefix DecimalFrame DecimalCommit.
Require Import CheckedAdd AddFlag FrameBytes.

Definition choose_sign rs ram out last :=
  exists t, decimal_sign_instr rs t /\
    ((register_lookup _PC t = Ox"0000000000102A88" /\ out = ram /\ last = t) \/
     (register_lookup _PC t = Ox"0000000000102A80" /\ prefix_minus t ram out last)).

Lemma select_sign rs z :
  I64 z -> uint (register_lookup R6 rs) = z mod 18446744073709551616 ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A7C" ->
  (exists t, decimal_sign_instr rs t) /\
  forall t, decimal_sign_instr rs t ->
    ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
    register_lookup SP_EL0 t = register_lookup SP_EL0 rs /\
    register_lookup R5 t = register_lookup R5 rs /\
    register_lookup _PC t = if z <? 0 then Ox"0000000000102A80" else Ox"0000000000102A88".
Proof.
  intros I V R E P.
  assert (U : user_branch rs) by exact (proj1 (proj1 (proj1 R))).
  split.
  - eexists. apply (decimal_sign_loaded _ _ U P E). reflexivity.
  - intros t H. apply (decimal_sign_loaded _ _ U P E) in H. subst t.
    unfold send_unsigned. rewrite subrange_full_64.
    pose proof (bit_clear_signed _ _ I V) as B.
    unfold bit_clear in B. rewrite B.
    destruct (z <? 0); unfold pc_after,decimal_sign_result,reset,clear_branch;
      cbn [negb]; simplify_regs; cbv beta iota zeta; try unfold pc_next.
    all: split; [preserve_ready; exact R|].
    all: simplify_regs; rewrite ?P,?E; repeat split; reflexivity.
Qed.
Print Assumptions select_sign.

Theorem sign_exact rs ram initial bs z :
  I64 z -> uint (register_lookup R6 rs) = z mod 18446744073709551616 ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A7C" ->
  (List.length bs <= 19)%nat ->
  suffix_frame initial ram buffer_end (uint (register_lookup R5 rs)) bs ->
  (exists out last, choose_sign rs ram out last) /\
  forall out last, choose_sign rs ram out last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = Ox"0000000000102A88" /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    suffix_frame initial out buffer_end (uint (register_lookup R5 last))
      (if z <? 0 then 45::bs else bs).
Proof.
  intros I V R E P L F.
  destruct (select_sign rs z I V R E P) as ((t&T)&All).
  split.
  - destruct (All t T) as (Rt&Et&_&C&Pt). rewrite <- C in F.
    destruct (z <? 0).
    + destruct (proj1 (prefix_minus_exact t ram initial bs Rt Et Pt L F)) as (out&last&M).
      exists out,last,t. split; [exact T|right;auto].
    + exists ram,t,t. split; [exact T|left;auto].
  - intros out last (mid&Branch&Next).
    destruct (All mid Branch) as (Rm&Em&Stack&C&Pm). rewrite <- C in F.
    assert (Ne : (Ox"0000000000102A80":mword 64) <> Ox"0000000000102A88")
      by (vm_compute;congruence).
    rewrite <- Stack. destruct (z <? 0); destruct Next as [(A&->&->)|(A&Move)].
    + exfalso. apply Ne. now rewrite <- Pm.
    + exact (proj2 (prefix_minus_exact mid ram initial bs Rm Em Pm L F) out last Move).
    + exact (conj Rm (conj Em (conj Pm (conj eq_refl F)))).
    + exfalso. apply Ne. now rewrite <- A.
Qed.
Print Assumptions sign_exact.
