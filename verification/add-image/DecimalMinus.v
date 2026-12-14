(* The decimal formatter loads the ASCII minus sign into X1. *)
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
Require Import DecimalWords DecimalFetch.
Require DecimalLoaded.

Definition decimal_minus_argument :=
  decode_movz_aarch64_instrs_integer_ins_ext_insert_movewide
    ('b"00001") (Ox"002D") ('b"00") ('b"10") ('b"1").

Lemma decimal_minus_word pc :
  __DecodeA64 pc (decimal_word 34) = SEE_guard 698 decimal_minus_argument.
Proof.
  replace (decimal_word 34) with (Ox"D28005A1" : mword 32) by reflexivity. chain.
Qed.

Definition minus_state rs :=
  register_set R1 (Ox"000000000000002D")
    (register_set SEE 698 (reset rs)).

Lemma decimal_minus_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 34)) s tt <->
  s = minus_state rs.
Proof.
  rewrite decimal_minus_word. unfold decimal_minus_argument,minus_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Definition decimal_minus_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R1) nil))) (decimal_word 34).

Definition decimal_minus_next rs := pc_next (minus_state (clear_branch rs)).

Lemma decimal_minus_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A80" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_minus_instr rs last <-> last = decimal_minus_next rs).
Proof.
  intros P E. unfold decimal_minus_instr.
  rewrite (decimal_fragment_step _ _ _ _ (minus_state (clear_branch rs))).
  - unfold pc_after,decimal_minus_next,minus_state,reset,clear_branch.
    simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. rewrite decimal_minus_word.
    unfold decimal_minus_argument,reset,ranged. permit.
  - intros pc s. apply decimal_minus_step.
  - unfold minus_state,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_minus_word.
Print Assumptions decimal_minus_step.
Print Assumptions decimal_minus_loaded.

Lemma sign_store_word : decimal_word 35 = decimal_word 30.
Proof. reflexivity. Qed.

Lemma sign_store_fetch rs :
  register_lookup _PC rs = Ox"0000000000102A84" ->
  decimal_fetch rs (decimal_word 30).
Proof.
  intro P. rewrite <- sign_store_word. unfold decimal_fetch. rewrite P.
  vm_compute. reflexivity.
Qed.
Print Assumptions sign_store_fetch.
