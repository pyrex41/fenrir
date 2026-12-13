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

(* Read the byte indexed by the running count. *)
Theorem scan_byte_word pc :
  __DecodeA64 pc (wrapper_word 41) =
  SEE_guard 656
    (undefined_MemOp tt >>= fun _ : MemOp =>
     undefined_bool tt >>= fun _ : bool =>
     undefined_Constraint tt >>= fun _ : Constraint =>
     execute_aarch64_instrs_memory_single_general_register
       8 ExtendType_UXTX 1 MemOp_LOAD 0 false false 32 false 0 false 2 true false false).
Proof. replace (wrapper_word 41) with (Ox"38616802" : mword 32) by reflexivity. chain. Qed.
Print Assumptions scan_byte_word.
