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
Require Import FormatShiftWord.
Lemma shift_masks :
  DecodeBitMasks ('b"1") ('b"111111") ('b"000001") false 64 =
    returnM (Ox"FFFFFFFFFFFFFFFF",Ox"7FFFFFFFFFFFFFFF").
Proof. vm_compute. reflexivity. Qed.
Print Assumptions shift_masks.

Definition shift_body (op:M unit) :=
  undefined_bool tt >>= fun _ : bool =>
  undefined_bool tt >>= fun _ : bool =>
  undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
  undefined_bitvector (__id 64) >>= fun _ : bits 64 => op.

Lemma shift_decode pc :
  __DecodeA64 pc (wrapper_word 27) = SEE_guard 78
    (shift_body (execute_aarch64_instrs_integer_bitfield 0 64 false true 0 1 63
      (Ox"7FFFFFFFFFFFFFFF") (Ox"FFFFFFFFFFFFFFFF"))).
Proof.
  rewrite shift_word.
  transitivity (SEE_guard 78 (shift_body
    (DecodeBitMasks ('b"1") ('b"111111") ('b"000001") false 64 >>= fun '(w,t) =>
      execute_aarch64_instrs_integer_bitfield 0 64 false true 0 1 63 t w))).
  - reflexivity.
  - rewrite shift_masks. reflexivity.
Qed.
Print Assumptions shift_decode.
