Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget
  SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.

Require Import DecimalWords.

Lemma decimal_compare_decode pc :
  __DecodeA64 pc (decimal_word 25) =
    SEE_guard 21
      (undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
       execute_aarch64_instrs_integer_arithmetic_add_sub_immediate
         31 64 (Ox"0000000000000000") 0 true true).
Proof.
  replace (decimal_word 25) with (Ox"F100001F" : mword 32) by reflexivity. chain.
Qed.
Print Assumptions decimal_compare_decode.

Definition decimal_compare_writes :=
  cons (Name SEE) (cons (Name PSTATE) (cons (Name PSTATE)
    (cons (Name PSTATE) (cons (Name PSTATE) nil)))).

Lemma decimal_compare_policy pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 25))
    decimal_compare_writes.
Proof.
  rewrite decimal_compare_decode. unfold reset,decimal_compare_writes. permit.
Qed.
Print Assumptions decimal_compare_policy.
Definition decimal_compared (x : mword 64) rs :=
  let y : mword 64 := autocast (T:=mword) (subrange_vec_dec x (64-1) 0) in
  let flags := snd (AddWithCarry y (not_vec (Ox"0000000000000000" : mword 64)) ('b"1" : mword 1)) in
  let p := register_lookup PSTATE rs in
  let n := {[ p with ProcState_N := subrange_vec_dec flags 3 3 ]} in
  let z := {[ n with ProcState_Z := subrange_vec_dec flags 2 2 ]} in
  let c := {[ z with ProcState_C := subrange_vec_dec flags 1 1 ]} in
  let v := {[ c with ProcState_V := subrange_vec_dec flags 0 0 ]} in
  register_set PSTATE v (register_set PSTATE c
    (register_set PSTATE z (register_set PSTATE n (register_set SEE 21 (reset rs))))).
Lemma decimal_compare_step pc rs s :
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 25)) s tt <->
   s = decimal_compared (register_lookup R0 rs) rs).
Proof.
   unfold decimal_compared. rewrite decimal_compare_decode. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions decimal_compare_step.
