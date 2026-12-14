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

(* Fenrir formats its result one binary digit at a time. *)
Lemma ascii_word pc :
  __DecodeA64 pc (wrapper_word 24) = SEE_guard 18 (addi 3 (Ox"0000000000000030") 3).
Proof. replace (wrapper_word 24) with (Ox"9100C063" : mword 32) by reflexivity. chain. Qed.
Print Assumptions ascii_word.
Lemma low_digit_word pc :
  __DecodeA64 pc (wrapper_word 23) = SEE_guard 40
   (decode_and_log_imm_aarch64_instrs_integer_logical_immediate
      ('b"00011") ('b"00000") ('b"000000") ('b"000000") ('b"1") ('b"00") ('b"1")).
Proof. replace (wrapper_word 23) with (Ox"92400003" : mword 32) by reflexivity. chain. Qed.
Print Assumptions low_digit_word.
