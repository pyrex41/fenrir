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
Require Import DecimalWords DecimalFetch DecimalBuffer DecimalTen.

Definition reserve_instr := decimal_fragment (ranged restore_writes) (decimal_word 21).
Definition reserve_next rs := pc_next (decimal_buffered (clear_branch rs)).
Definition ten_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R4) nil))) (decimal_word 23).
Definition ten_next rs := pc_next (set_DecimalTen (clear_branch rs)).

Lemma reserve_loaded rs last :
  sp0 rs -> register_lookup _PC rs = Ox"0000000000102A4C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (reserve_instr rs last <-> last = reserve_next rs).
Proof.
  intros S P E. unfold reserve_instr.
  assert (SC : sp0 (clear_branch rs)) by (unfold sp0,clear_branch; simplify_regs;exact S).
  rewrite (decimal_fragment_step _ _ _ _ (decimal_buffered (clear_branch rs))).
  - unfold pc_after,reserve_next,decimal_buffered,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_buffer_safe. exact SC.
  - intros pc s. apply decimal_buffer_step. exact SC.
  - unfold decimal_buffered,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma ten_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A54" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (ten_instr rs last <-> last = ten_next rs).
Proof.
  intros P E. unfold ten_instr.
  rewrite (decimal_fragment_step _ _ _ _ (set_DecimalTen (clear_branch rs))).
  - unfold pc_after,ten_next,set_DecimalTen,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply safe_DecimalTen.
  - intros pc s. apply step_DecimalTen.
  - unfold set_DecimalTen,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions reserve_loaded.
Print Assumptions ten_loaded.
