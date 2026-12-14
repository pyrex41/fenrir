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
Require Import DecimalBuffer DecimalCursor DecimalTen DecimalSaveSign DecimalSetup.
Require Import SiteWalk SiteReady CallerRead.

Definition reserve rs last := exists a b c,
  reserve_instr rs a /\ decimal_cursor_instr a b /\ ten_instr b c /\ decimal_save_sign_instr c last.

Theorem reserve_exact rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A4C" ->
  register_lookup SP_EL0 rs = caller_slot ->
  (exists last, reserve rs last) /\
  forall last, reserve rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = Ox"0000000000102A5C" /\
    register_lookup R4 last = Ox"000000000000000A" /\
    register_lookup R5 last = caller_slot /\
    register_lookup R6 last = register_lookup R0 rs /\
    register_lookup R0 last = register_lookup R0 rs /\
    uint (register_lookup SP_EL0 last) = uint caller_slot - 32.
Proof.
  intros R E P S.
  assert (SP : sp0 rs) by exact (proj1 (proj1 (proj2 (proj1 R)))).
  set (a := reserve_next rs). set (b := decimal_cursor_next a). set (c := ten_next b).
  assert (A : forall x, reserve_instr rs x <-> x = a)
    by (intro x; apply reserve_loaded;assumption).
  assert (B : forall x, decimal_cursor_instr a x <-> x = b).
  { intro x. apply decimal_cursor_loaded; unfold a,reserve_next,decimal_buffered,pc_next,
      sp0,reset,clear_branch; simplify_regs; [exact SP|rewrite P;reflexivity|exact E]. }
  assert (C : forall x, ten_instr b x <-> x = c).
  { intro x. apply ten_loaded; unfold b,a,decimal_cursor_next,decimal_cursor,
      reserve_next,decimal_buffered,pc_next,reset,clear_branch; simplify_regs;
      [rewrite P;reflexivity|exact E]. }
  assert (D : forall x, decimal_save_sign_instr c x <-> x = decimal_save_sign_next c).
  { intro x. apply decimal_save_sign_loaded; unfold c,b,a,ten_next,set_DecimalTen,
      decimal_cursor_next,decimal_cursor,reserve_next,decimal_buffered,pc_next,reset,clear_branch;
      simplify_regs; [rewrite P;reflexivity|exact E]. }
  split.
  - exists (decimal_save_sign_next c),a,b,c. rewrite A,B,C,D. auto.
  - intros last (x&y&u&X&Y&U&L). apply A in X. subst x. apply B in Y. subst y.
    apply C in U. subst u. apply D in L. subst last.
    unfold c,b,a,decimal_save_sign_next,decimal_saved_sign,ten_next,set_DecimalTen,
      decimal_cursor_next,decimal_cursor,reserve_next,decimal_buffered,pc_next,reset,clear_branch.
    split; [preserve_ready;exact R|]. simplify_regs. rewrite P,E,S. repeat split;reflexivity.
Qed.
Print Assumptions reserve_exact.
