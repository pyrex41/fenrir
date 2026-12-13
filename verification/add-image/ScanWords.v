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

Lemma scan_increment pc :
  __DecodeA64 pc (wrapper_word 42) = SEE_guard 18 (addi 1 (Ox"0000000000000001") 1).
Proof. replace (wrapper_word 42) with (Ox"91000421" : mword 32) by reflexivity. chain. Qed.

Lemma scan_branch pc :
  __DecodeA64 pc (wrapper_word 43) =
  SEE_guard 117 (execute_aarch64_instrs_branch_conditional_compare
    32 false (Ox"FFFFFFFFFFFFFFF8") 2).
Proof. replace (wrapper_word 43) with (Ox"35FFFFC2" : mword 32) by reflexivity. chain. Qed.
Print Assumptions scan_increment.
Print Assumptions scan_branch.
