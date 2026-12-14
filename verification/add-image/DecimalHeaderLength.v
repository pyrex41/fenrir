(* Decimal word 44 sets the 15-byte console header length in X1. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget
  SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import SailGuarded DecimalWords DecimalFetch WrapperSelect PrefixSteps SailCheckMark.


Definition header_length := decimal_fragment (ranged mark_writes) (decimal_word 44).

Lemma header_length_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102AA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (header_length rs last <-> last = pc_next (marked (clear_branch rs) (Ox"000000000000000F"))).
Proof.
  intros P E. unfold header_length.
  rewrite (decimal_fragment_step _ _ _ _ (marked (clear_branch rs) (Ox"000000000000000F"))).
  - unfold pc_after,marked,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply size_safe.
  - intros pc s. apply size_step.
  - unfold marked,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions header_length_loaded.
