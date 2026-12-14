(* The decimal formatter's TBZ X6,#63 at wrapper index 33. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z
  bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalFetch DecimalWrapper FormatBranch.
Require Import DecimalSignWord.
Lemma test_fields pc :
  __DecodeA64 pc (decimal_word 33) =
  SEE_guard 1010 (execute_aarch64_instrs_branch_conditional_test
    63 ('b"0") 64 (Ox"000000000000000C") 6).
Proof.
  rewrite decimal_sign_word. f_equal.
  unfold decode_tbz_aarch64_instrs_branch_conditional_test.
  cbv zeta.
  lazymatch goal with
  | |- context [execute_aarch64_instrs_branch_conditional_test ?b ?v ?w ?o ?r] =>
    assert (B : b = 63) by (vm_compute; reflexivity);
    assert (V : v = ('b"0" : mword 1)) by (apply bv_eq; vm_compute; reflexivity);
    assert (W : w = 64) by (vm_compute; reflexivity);
    assert (O : o = (Ox"000000000000000C" : mword 64)) by (apply bv_eq; vm_compute; reflexivity);
    assert (R : r = 6) by (vm_compute; reflexivity)
  end.
  rewrite B,V,W,O,R. reflexivity.
Qed.
Print Assumptions test_fields.
