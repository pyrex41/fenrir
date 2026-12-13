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
Definition prefix_adr :=
  undefined_bitvector 64 >>= fun _ : bits 64 =>
  execute_aarch64_instrs_integer_arithmetic_address_pc_rel 0 (Ox"0000000000000038") false.
Lemma prefix_address pc :
  __DecodeA64 pc (wrapper_word 35) = SEE_guard 34 prefix_adr.
Proof. replace (wrapper_word 35) with (Ox"100001C0" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Lemma prefix_size pc :
  __DecodeA64 pc (wrapper_word 36) = SEE_guard 698 (status (Ox"000F")).
Proof. replace (wrapper_word 36) with (Ox"D28001E1" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Lemma prefix_call pc :
  __DecodeA64 pc (wrapper_word 37) = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"FFFFFFFFFFFFF814")).
Proof. replace (wrapper_word 37) with (Ox"97FFFE05" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Print Assumptions prefix_address.
Print Assumptions prefix_size.
Print Assumptions prefix_call.
