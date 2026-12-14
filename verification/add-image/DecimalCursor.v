(* The decimal wrapper records the end of its stack buffer in X5. *)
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

Definition decimal_cursor_argument :=
  undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
  execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 5 64
    (Ox"0000000000000020") 31 false false.

Lemma decimal_cursor_word pc :
  __DecodeA64 pc (decimal_word 22) = SEE_guard 18 decimal_cursor_argument.
Proof.
  replace (decimal_word 22) with (Ox"910083E5" : mword 32) by reflexivity.
  chain.
Qed.

Definition decimal_cursor_base (x:mword 64) :=
  fst (AddWithCarry x (Ox"0000000000000020" : mword 64) ('b"0" : mword 1)).

Definition decimal_cursor rs :=
  register_set R5 (decimal_cursor_base (register_lookup SP_EL0 rs))
    (register_set SEE 18 (reset rs)).

Lemma decimal_cursor_step pc rs s :
  sp0 rs ->
  sexec (reset rs) (__DecodeA64 pc (decimal_word 22)) s tt <->
  s = decimal_cursor rs.
Proof.
  unfold sp0. intro SP. rewrite decimal_cursor_word. unfold decimal_cursor_argument,decimal_cursor,decimal_cursor_base,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.

Lemma decimal_cursor_safe pc rs :
  sp0 rs ->
  permitted (reset rs) (__DecodeA64 pc (decimal_word 22))
    (cons (Name SEE) (cons (Name R5) nil)).
Proof.
  unfold sp0. intro SP. rewrite decimal_cursor_word. unfold decimal_cursor_argument,reset. permit.
Qed.

Definition decimal_cursor_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R5) nil))) (decimal_word 22).
Definition decimal_cursor_next rs :=
  pc_next (decimal_cursor (clear_branch rs)).

Lemma decimal_cursor_loaded rs last :
  sp0 rs ->
  register_lookup _PC rs = Ox"0000000000102A50" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_cursor_instr rs last <-> last = decimal_cursor_next rs).
Proof.
  intros SP P E. unfold decimal_cursor_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_cursor (clear_branch rs))).
  - unfold pc_after,decimal_cursor_next,decimal_cursor,decimal_cursor_base,
      reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_cursor_safe. unfold sp0,clear_branch. simplify_regs. exact SP.
  - intros pc s. apply decimal_cursor_step. unfold sp0,clear_branch. simplify_regs. exact SP.
  - unfold decimal_cursor,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_cursor_word.
Print Assumptions decimal_cursor_step.
Print Assumptions decimal_cursor_safe.
Print Assumptions decimal_cursor_loaded.
