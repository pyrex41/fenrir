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
Require Import DecimalLimit DecimalCount DecimalLength DecimalPointer DecimalCursor
  SiteWalk SiteReady CallerRead.

Definition arguments rs last :=
  exists a b, decimal_limit_instr rs a /\ length_instr a b /\ decimal_pointer_instr b last.

Theorem arguments_exact rs n :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A88" ->
  uint (register_lookup SP_EL0 rs) = uint caller_slot - 32 ->
  0 <= n <= 20 -> uint (register_lookup R5 rs) + n = uint caller_slot ->
  (exists last, arguments rs last) /\
  forall last, arguments rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = Ox"0000000000102A94" /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    register_lookup R0 last = register_lookup R5 rs /\
    uint (register_lookup R1 last) = n.
Proof.
  intros R E P S L Size.
  assert (SP : sp0 rs) by exact (proj1 (proj1 (proj2 (proj1 R)))).
  set (a := decimal_limit_next rs). set (b := length_next a).
  assert (A : forall x, decimal_limit_instr rs x <-> x = a)
    by (intro x; apply decimal_limit_loaded;assumption).
  assert (B : forall x, length_instr a x <-> x = b).
  { intro x. apply length_loaded; unfold a,decimal_limit_next,decimal_limit,pc_next,
      reset,clear_branch; simplify_regs; [rewrite P;reflexivity|exact E]. }
  assert (C : forall x, decimal_pointer_instr b x <-> x = decimal_pointer_next b).
  { intro x. apply decimal_pointer_loaded; unfold b,a,length_next,decimal_length,
      decimal_limit_next,decimal_limit,pc_next,reset,clear_branch; simplify_regs;
      [rewrite P;reflexivity|exact E]. }
  split.
  - exists (decimal_pointer_next b),a,b. rewrite A,B,C. auto.
  - intros last (x&y&X&Y&Z). apply A in X. subst x. apply B in Y. subst y.
    apply C in Z. subst last.
    unfold b,a,decimal_pointer_next,decimal_pointer_state,length_next,decimal_length,
      decimal_limit_next,decimal_limit,pc_next,reset,clear_branch.
    split; [preserve_ready;exact R|]. simplify_regs. rewrite E,P,(limit_value _ S).
    do 4 (split; [reflexivity|]). apply count_value;assumption.
Qed.
Print Assumptions arguments_exact.
