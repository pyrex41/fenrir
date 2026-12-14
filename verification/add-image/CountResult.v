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
Require Application.
Require Import WrapperSelect SailSite SailCheckMark.

Require Import CountStep CountMath.
Definition counter_result (r:register (mword 64)) rs n :=
  uint (register_lookup r rs) = n-1 /\
  ProcState_Z (register_lookup PSTATE rs) =
    (if Z.eqb n 1 then ('b"1") else ('b"0") : mword 1).

Lemma count_flags_zero flags rs :
  ProcState_Z (register_lookup PSTATE (count_flags flags rs)) = subrange_vec_dec flags 2 2.
Proof.
  unfold count_flags. rewrite register_lookup_set. destruct (register_lookup PSTATE rs).
  reflexivity.
Qed.
Print Assumptions count_flags_zero.

Theorem counter_result_3 pc rs s :
  0 < uint (register_lookup R3 rs) ->
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 13)) s tt ->
  counter_result R3 s (uint (register_lookup R3 rs)).
Proof.
  intros P Run. apply count_exec_3 in Run. subst s.
  unfold counter_result,counted. rewrite register_lookup_set.
  split;[now apply decrement_value|].
  rewrite irrelevant_register_set by reflexivity. rewrite count_flags_zero.
  now apply decrement_zero.
Qed.
Print Assumptions counter_result_3.

Theorem counter_result_6 pc rs s :
  0 < uint (register_lookup R6 rs) ->
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 15)) s tt ->
  counter_result R6 s (uint (register_lookup R6 rs)).
Proof.
  intros P Run. apply count_exec_6 in Run. subst s.
  unfold counter_result,counted. rewrite register_lookup_set.
  split;[now apply decrement_value|].
  rewrite irrelevant_register_set by reflexivity. rewrite count_flags_zero.
  now apply decrement_zero.
Qed.
Print Assumptions counter_result_6.
