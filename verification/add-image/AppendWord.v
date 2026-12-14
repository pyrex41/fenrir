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

Lemma append_word pc : __DecodeA64 pc (wrapper_word 11) =
  SEE_guard 55 (undefined_bool tt >>= fun _ : bool =>
  undefined_LogicalOp tt >>= fun _ : LogicalOp =>
  DecodeShift ('b"00") >>= fun shift_type : ShiftType =>
  execute_aarch64_instrs_integer_logical_shiftedreg
    0 64 false 0 4 LogicalOp_ORR false 1 shift_type).
Proof. replace (wrapper_word 11) with (Ox"AA000480" : mword 32) by reflexivity. chain. Qed.
Print Assumptions append_word.
