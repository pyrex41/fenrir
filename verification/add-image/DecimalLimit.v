(* The decimal wrapper records the end of its stack buffer in X1. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalFetch.
Require DecimalLoaded.

Definition decimal_limit_argument :=
  undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
  execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 1 64
    (Ox"0000000000000020") 31 false false.

Lemma decimal_limit_word pc :
  __DecodeA64 pc (decimal_word 36) = SEE_guard 18 decimal_limit_argument.
Proof.
  replace (decimal_word 36) with (Ox"910083E1" : mword 32) by reflexivity.
  chain.
Qed.

Require Import DecimalCursor.

Definition decimal_limit rs :=
  register_set R1 (decimal_cursor_base (register_lookup SP_EL0 rs))
    (register_set SEE 18 (reset rs)).

Lemma decimal_limit_step pc rs s :
  sp0 rs ->
  sexec (reset rs) (__DecodeA64 pc (decimal_word 36)) s tt <->
  s = decimal_limit rs.
Proof.
  unfold sp0. intro SP. rewrite decimal_limit_word. unfold decimal_limit_argument,decimal_limit,decimal_cursor_base,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.

Lemma decimal_limit_safe pc rs :
  sp0 rs ->
  permitted (reset rs) (__DecodeA64 pc (decimal_word 36))
    (cons (Name SEE) (cons (Name R1) nil)).
Proof.
  unfold sp0. intro SP. rewrite decimal_limit_word. unfold decimal_limit_argument,reset. permit.
Qed.

Definition decimal_limit_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R1) nil))) (decimal_word 36).
Definition decimal_limit_next rs :=
  pc_next (decimal_limit (clear_branch rs)).

Lemma decimal_limit_loaded rs last :
  sp0 rs ->
  register_lookup _PC rs = Ox"0000000000102A88" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_limit_instr rs last <-> last = decimal_limit_next rs).
Proof.
  intros SP P E. unfold decimal_limit_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_limit (clear_branch rs))).
  - unfold pc_after,decimal_limit_next,decimal_limit,decimal_cursor_base,
      reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_limit_safe. unfold sp0,clear_branch. simplify_regs. exact SP.
  - intros pc s. apply decimal_limit_step. unfold sp0,clear_branch. simplify_regs. exact SP.
  - unfold decimal_limit,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_limit_word.
Print Assumptions decimal_limit_step.
Print Assumptions decimal_limit_safe.
Print Assumptions decimal_limit_loaded.
