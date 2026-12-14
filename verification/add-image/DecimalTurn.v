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
Require Import DecimalMove DecimalBranch FormatBranch CountMath SiteWalk SiteReady.

Definition turn rs last := exists moved, decimal_move_instr rs moved /\ decimal_branch_instr moved last.
Definition more rs := negb (Z.eqb (uint (register_lookup R2 rs)) 0).
Definition digit_pc (again:bool) : mword 64 :=
  if again then Ox"0000000000102A64" else Ox"0000000000102A7C".

Theorem turn_exact rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A74" ->
  (exists last, turn rs last) /\
  forall last, turn rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = digit_pc (more last) /\
    register_lookup R2 last = register_lookup R3 rs /\
    register_lookup R4 last = register_lookup R4 rs /\
    register_lookup R5 last = register_lookup R5 rs /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    register_lookup R6 last = register_lookup R6 rs.
Proof.
  intros R E P.
  set (m := decimal_move_next rs).
  assert (Ready : ready_at m).
  { unfold m,decimal_move_next,pc_next,decimal_moved,reset,clear_branch. preserve_ready. exact R. }
  assert (Enc : register_lookup __ThisInstrEnc m = __A64).
  { unfold m,decimal_move_next,pc_next,decimal_moved,reset,clear_branch. simplify_regs. exact E. }
  assert (PC : register_lookup _PC m = Ox"0000000000102A78").
  { unfold m,decimal_move_next,pc_next,decimal_moved,reset,clear_branch. simplify_regs.
    rewrite P. reflexivity. }
  assert (U : user_branch m) by exact (proj1 (proj1 (proj1 Ready))).
  split.
  - eexists. exists m. split; [apply (decimal_move_loaded _ _ P E);reflexivity|].
    apply (decimal_branch_loaded _ _ U PC Enc). reflexivity.
  - intros last (moved&Move&Branch).
    apply (decimal_move_loaded _ _ P E) in Move. subst moved.
    apply (decimal_branch_loaded _ _ U PC Enc) in Branch. subst last.
    unfold test_remaining. rewrite subrange_full_64,zero_uint.
    destruct (Z.eqb (uint (register_lookup R2 m)) 0) eqn:Z;
      unfold pc_after,decimal_branch_result,reset,clear_branch; simplify_regs;
      cbn [Bool.eqb]; simplify_regs; cbv beta iota zeta; try unfold pc_next.
    all: split; [preserve_ready;exact Ready|].
    all: unfold more; simplify_regs; rewrite Z; rewrite ?PC,?Enc;
      unfold m,decimal_move_next,pc_next,decimal_moved,reset,clear_branch;
      simplify_regs; repeat split;reflexivity.
Qed.
Print Assumptions turn_exact.
