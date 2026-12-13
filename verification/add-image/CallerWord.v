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
Theorem load_caller pc :
  __DecodeA64 pc (wrapper_word 47) =
  SEE_guard 628
    (undefined_MemOp tt >>= fun _ : MemOp =>
     undefined_bool tt >>= fun _ : bool =>
     undefined_Constraint tt >>= fun _ : Constraint =>
     execute_aarch64_instrs_memory_single_general_immediate_signed_post_idx
       64 MemOp_LOAD 31 false (Ox"0000000000000010") true 64 false false 30 true false true).
Proof. replace (wrapper_word 47) with (Ox"F84107FE" : mword 32) by reflexivity. chain. Qed.
Print Assumptions load_caller.
Lemma wrapper_return_word : wrapper_word 48 = at_setter 2.
Proof. reflexivity. Qed.
Print Assumptions wrapper_return_word.
