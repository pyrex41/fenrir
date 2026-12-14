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

Require Import CountWords.
Definition minus_one (x:mword 64) :=
  AddWithCarry x (not_vec (Ox"0000000000000001" : mword 64)) ('b"1" : mword 1).

Definition count_flags (flags:mword 4) rs :=
  let p := register_lookup PSTATE rs in
  let n := {[ p with ProcState_N := subrange_vec_dec flags 3 3 ]} in
  let z := {[ n with ProcState_Z := subrange_vec_dec flags 2 2 ]} in
  let c := {[ z with ProcState_C := subrange_vec_dec flags 1 1 ]} in
  let v := {[ c with ProcState_V := subrange_vec_dec flags 0 0 ]} in
  register_set PSTATE v (register_set PSTATE c
    (register_set PSTATE z (register_set PSTATE n rs))).

Definition counted (r:register (mword 64)) rs :=
  let result := minus_one (register_lookup r rs) in
  register_set r (fst result) (count_flags (snd result) (register_set SEE 21 (reset rs))).

Definition count_writes (r:register (mword 64)) :=
  [Name SEE; Name PSTATE; Name PSTATE; Name PSTATE; Name PSTATE; Name r]%list.

Ltac finish_count :=
  unfold counted,count_flags,reset; simplify_regs; finish_regs.
Lemma count_exec_3 pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 13)) s tt <-> s = counted R3 rs.
Proof.
  rewrite bit_count_down. unfold decrement,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_count.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_count].
Qed.
Lemma count_safe_3 pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 13)) (count_writes R3).
Proof. rewrite bit_count_down. unfold decrement,reset,count_writes. permit. Qed.
Print Assumptions count_exec_3.
Print Assumptions count_safe_3.
Lemma count_exec_6 pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 15)) s tt <-> s = counted R6 rs.
Proof.
  rewrite pair_count_down. unfold decrement,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_count.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_count].
Qed.
Lemma count_safe_6 pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 15)) (count_writes R6).
Proof. rewrite pair_count_down. unfold decrement,reset,count_writes. permit. Qed.
Print Assumptions count_exec_6.
Print Assumptions count_safe_6.
