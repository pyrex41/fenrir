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
Lemma result_address pc :
  __DecodeA64 pc (wrapper_word 29) = SEE_guard 18 (addi 0 (Ox"0000000000000000") 31).
Proof. replace (wrapper_word 29) with (Ox"910003E0" : mword 32) by reflexivity. chain. Qed.
Lemma result_size pc :
  __DecodeA64 pc (wrapper_word 30) = SEE_guard 698 (status (Ox"0040")).
Proof. replace (wrapper_word 30) with (Ox"D2800801" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Lemma result_call pc :
  __DecodeA64 pc (wrapper_word 31) = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"FFFFFFFFFFFFF82C")).
Proof. replace (wrapper_word 31) with (Ox"97FFFE0B" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Print Assumptions result_address.
Print Assumptions result_size.
Print Assumptions result_call.
