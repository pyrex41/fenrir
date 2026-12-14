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

Require Import FormatStep OutputDigit.
Definition low_next rs := pc_next (low_state (clear_branch rs)).
Definition ascii_next rs := pc_next (ascii_state (clear_branch rs)).

Theorem ascii_position rs u j :
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  uint (register_lookup R3 (ascii_next (low_next rs))) = output_digit u j.
Proof.
  intro Q. unfold ascii_next,low_next,pc_next,ascii_state,low_state,clear_branch.
  simplify_regs. rewrite chez_0014_sum.
  change (uint (Ox"0000000000000030" : mword 64)) with 48.
  assert (D:uint (and_vec (register_lookup R0 rs) (Ox"0000000000000001")) =
            Z.land (uint (register_lookup R0 rs)) 1).
  { rewrite !word_unsigned.
    change (bv_unsigned (bv_and (register_lookup R0 rs) (Ox"0000000000000001")) =
            Z.land (bv_unsigned (register_lookup R0 rs)) 1).
    rewrite bv_and_unsigned. reflexivity. }
  rewrite D,Q,Z.add_comm, (proj1 (output_extraction u j)).
  apply Z.mod_small. unfold output_digit.
  pose proof (Z.mod_pos_bound (u / 2^Z.of_nat j) 2 ltac:(lia)). lia.
Qed.
Print Assumptions ascii_position.
