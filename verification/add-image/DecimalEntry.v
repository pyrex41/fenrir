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
Require Import CheckedAdd AddFlag DecimalWords DecimalFetch DecimalCompare DecimalNegate
  DecimalAbsolute DecimalDigits SiteWalk SiteReady.
Require Import DecimalPrepare DecimalReserve CallerRead.

Definition enter_digits rs last :=
  exists a b, reserve rs a /\ cmp_instr a b /\ cneg_instr b last.

Lemma cneg_value rs z :
  I64 z -> uint (register_lookup R0 rs) = z mod 18446744073709551616 ->
  uint (register_lookup R2 (cneg_next (cmp_next rs))) = signed_magnitude z.
Proof.
  intros I U.
  pose proof (magnitude_value (clear_branch rs) (register_lookup R0 rs) z I U
    ltac:(unfold clear_branch;simplify_regs;reflexivity)) as M.
  unfold cneg_next,cmp_next,pc_next,magnitude_state,ge_zero,clear_branch.
  unfold magnitude_state,ge_zero,clear_branch in M.
  rewrite register_lookup_set in M. simplify_regs. exact M.
Qed.

Theorem enter_digits_exact rs z :
  I64 z -> uint (register_lookup R0 rs) = z mod 18446744073709551616 ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A4C" ->
  register_lookup SP_EL0 rs = caller_slot ->
  (exists last, enter_digits rs last) /\
  forall last, enter_digits rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = Ox"0000000000102A64" /\
    register_lookup R4 last = Ox"000000000000000A" /\
    register_lookup R5 last = caller_slot /\
    uint (register_lookup SP_EL0 last) = uint caller_slot - 32 /\
    uint (register_lookup R6 last) = z mod 18446744073709551616 /\
    uint (register_lookup R2 last) = signed_magnitude z.
Proof.
  intros I U R E P S.
  destruct (reserve_exact _ R E P S) as ((a&A)&All).
  assert (Steps : forall m, reserve rs m -> forall t,
      cneg_instr (cmp_next m) t <-> t = cneg_next (cmp_next m)).
  { intros m H t. destruct (All m H) as (Rm&Em&Pm&_).
    apply cneg_loaded.
    - unfold cmp_next,pc_next,decimal_compared,reset,clear_branch. simplify_regs. rewrite Pm. reflexivity.
    - unfold cmp_next,pc_next,decimal_compared,reset,clear_branch. simplify_regs. exact Em.
    - exact (proj2 (proj2 (proj1 (proj2 (proj1 (cmp_ready _ Rm)))))). }
  split.
  - destruct (All a A) as (_&Ea&Pa&_).
    exists (cneg_next (cmp_next a)),a,(cmp_next a).
    split; [exact A|]. rewrite (cmp_loaded _ _ Pa Ea),(Steps a A). auto.
  - intros last (m&b&M&B&N).
    destruct (All m M) as (Rm&Em&Pm&T&C&Sign&X&Stack).
    apply (cmp_loaded _ _ Pm Em) in B. subst b. apply (Steps m M) in N. subst last.
    split.
    + unfold cneg_next,pc_next,magnitude_state,reset,clear_branch. preserve_ready. apply cmp_ready. exact Rm.
    + pose proof (cneg_value m z I ltac:(now rewrite X)) as Mag.
      do 6 (split; [unfold cneg_next,cmp_next,pc_next,magnitude_state,clear_branch,decimal_compared,reset;
        simplify_regs;rewrite ?Em,?Pm,?T,?C,?Sign,?Stack,?U;reflexivity|]).
      exact Mag.
Qed.
Print Assumptions enter_digits_exact.
