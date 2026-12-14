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
Require Loaded.
Require Import WrapperSelect SailSite SailCheckMark.
Lemma space_cmp pc : __DecodeA64 pc (Ox"7100801F" : mword 32) =
  SEE_guard 21 (undefined_bitvector 32 >>= fun _ : mword 32 =>
    execute_aarch64_instrs_integer_arithmetic_add_sub_immediate
      31 32 (Ox"00000020") 0 true true).
Proof. chain. Qed.
Print Assumptions space_cmp.
Lemma space_sub pc : __DecodeA64 pc (Ox"51002400" : mword 32) =
  SEE_guard 20 (undefined_bitvector 32 >>= fun _ : mword 32 =>
    execute_aarch64_instrs_integer_arithmetic_add_sub_immediate
      0 32 (Ox"00000009") 0 false true).
Proof. chain. Qed.
Print Assumptions space_sub.
Lemma space_ccmp pc : __DecodeA64 pc (Ox"7A441800" : mword 32) =
  SEE_guard 122 (execute_aarch64_instrs_integer_conditional_compare_immediate
    (slice (Ox"7A441800" : mword 32) 12 4) 32 (slice (Ox"7A441800" : mword 32) 0 4) (zero_extend (slice (Ox"7A441800" : mword 32) 16 5) 32) 0 true).
Proof. chain. Qed.
Print Assumptions space_ccmp.
Lemma space_cset pc : __DecodeA64 pc (Ox"1A9F87E0" : mword 32) =
  SEE_guard 188 (execute_aarch64_instrs_integer_conditional_select
    (slice (Ox"1A9F87E0" : mword 32) 12 4) 0 32 true false 31 31).
Proof. chain. Qed.
Print Assumptions space_cset.
