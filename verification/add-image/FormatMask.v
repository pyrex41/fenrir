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

Require Import FormatWords.
Lemma single_mask :
  DecodeBitMasks ('b"1") ('b"000000") ('b"000000") true 64 =
    returnM (Ox"0000000000000001",Ox"0000000000000001").
Proof. vm_compute. reflexivity. Qed.
Print Assumptions single_mask.
Lemma low_digit_decode pc :
  __DecodeA64 pc (wrapper_word 23) = SEE_guard 40
   (undefined_bool tt >>= fun _ : bool =>
    undefined_LogicalOp tt >>= fun _ : LogicalOp =>
    undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
    execute_aarch64_instrs_integer_logical_immediate 3 64
      (Ox"0000000000000001") 0 LogicalOp_AND false).
Proof.
  rewrite low_digit_word. unfold decode_and_log_imm_aarch64_instrs_integer_logical_immediate.
  transitivity (SEE_guard 40
   (undefined_bool tt >>= fun _ : bool =>
    undefined_LogicalOp tt >>= fun _ : LogicalOp =>
    undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
    DecodeBitMasks ('b"1") ('b"000000") ('b"000000") true 64 >>= fun '(mask,_) =>
    execute_aarch64_instrs_integer_logical_immediate 3 64 mask 0 LogicalOp_AND false)).
  - reflexivity.
  - rewrite single_mask. reflexivity.
Qed.
Print Assumptions low_digit_decode.
