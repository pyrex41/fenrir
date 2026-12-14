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

Definition cmp_instr := decimal_fragment (ranged decimal_compare_writes) (decimal_word 25).
Definition cmp_next rs :=
  pc_next (decimal_compared (register_lookup R0 rs) (clear_branch rs)).
Definition cneg_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R2) nil))) (decimal_word 26).
Definition cneg_next rs := pc_next (magnitude_state (clear_branch rs)).

Lemma cmp_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A5C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (cmp_instr rs last <-> last = cmp_next rs).
Proof.
  intros P E. unfold cmp_instr.
  rewrite (decimal_fragment_step _ _ _ _
    (decimal_compared (register_lookup R0 rs) (clear_branch rs))).
  - unfold pc_after,cmp_next,decimal_compared,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_compare_policy.
  - intros pc s. rewrite decimal_compare_step. unfold clear_branch. simplify_regs. reflexivity.
  - unfold decimal_compared,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma cneg_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A60" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup SPESampleInFlight rs = false ->
  (cneg_instr rs last <-> last = cneg_next rs).
Proof.
  intros P E S. unfold cneg_instr.
  rewrite (decimal_fragment_step _ _ _ _ (magnitude_state (clear_branch rs))).
  - unfold pc_after,cneg_next,magnitude_state,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply magnitude_safe. unfold clear_branch. simplify_regs. exact S.
  - intros pc s. apply magnitude_step. unfold clear_branch. simplify_regs. exact S.
  - unfold magnitude_state,reset,clear_branch. simplify_regs. exact E.
Qed.

Require Import ReadyFlags.
Lemma cmp_ready rs : ready_at rs -> ready_at (cmp_next rs).
Proof.
  intro R. unfold cmp_next,pc_next. preserve_ready.
  set (s := clear_branch rs).
  assert (A : ready_at (register_set SEE 21 (reset s)))
    by (unfold s,reset,clear_branch; preserve_ready;exact R).
  assert (P : register_lookup PSTATE s = register_lookup PSTATE (register_set SEE 21 (reset s)))
    by (unfold reset; simplify_regs;reflexivity).
  unfold decimal_compared. rewrite P. apply ready_nzcv. exact A.
Qed.
Print Assumptions cmp_ready.
