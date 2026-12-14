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
Require Import SailGuarded DecimalWords DecimalQuotient DecimalRemainder DecimalPair.
Require DecimalLoaded.

Definition decimal_fetch rs instr :=
  option_map (Z_to_bv 32) (DecimalLoaded.read_at 5 (uint (register_lookup _PC rs)) 4)
    = Some instr.
Definition decimal_fragment (policy:regstate -> Mon unit -> Prop) instr rs last :=
  let m := __DecodeA64 (uint (register_lookup _PC rs)) instr in
  decimal_fetch rs instr /\ exists s t,
    sexec rs (write_reg __BranchTaken false) s tt /\
    policy (reset s) m /\ sexec (reset s) m t tt /\ increment t last.

Lemma decimal_fragment_step policy instr rs last output :
  decimal_fetch rs instr ->
  (forall pc, policy (reset (clear_branch rs)) (__DecodeA64 pc instr)) ->
  (forall pc s, sexec (reset (clear_branch rs)) (__DecodeA64 pc instr) s tt <-> s = output) ->
  register_lookup __ThisInstrEnc output = __A64 ->
  (decimal_fragment policy instr rs last <-> last = pc_after output).
Proof.
  intros Fetch Safe Step E. unfold decimal_fragment. split.
  - intros (_&s&t&A&_&B&C). apply clear_step in A. subst s.
    apply Step in B. subst t. now apply (move_pc _ _ E).
  - intro R. split; [exact Fetch|]. exists (clear_branch rs),output.
    split; [apply clear_step;reflexivity|]. split; [apply Safe|].
    split; [apply Step;reflexivity|now apply (move_pc _ _ E)].
Qed.

Definition divide_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R3) nil))) (decimal_word 27).
Definition subtract_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R1) nil))) (decimal_word 28).
Definition after_div rs := pc_next (divided (clear_branch rs)).
Definition after_rem rs := pc_next (subtracted (clear_branch rs)).

Lemma divide_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (divide_instr rs last <-> last = after_div rs).
Proof.
  intros P E T. unfold divide_instr.
  rewrite (decimal_fragment_step _ _ _ _ (divided (clear_branch rs))).
  - unfold pc_after,after_div,divided,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply quotient_safe. unfold clear_branch. simplify_regs. exact T.
  - intros pc s. apply quotient_step. unfold clear_branch. simplify_regs. exact T.
  - unfold divided,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma subtract_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A68" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (subtract_instr rs last <-> last = after_rem rs).
Proof.
  intros P E. unfold subtract_instr.
  rewrite (decimal_fragment_step _ _ _ _ (subtracted (clear_branch rs))).
  - unfold pc_after,after_rem,subtracted,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply remainder_safe.
  - intros pc s. apply remainder_step.
  - unfold subtracted,reset,clear_branch. simplify_regs. exact E.
Qed.

Definition digit_pair rs last := exists mid, divide_instr rs mid /\ subtract_instr mid last.

Theorem digit_pair_exact rs :
  register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (exists last, digit_pair rs last) /\
  forall last, digit_pair rs last ->
    let u := uint (register_lookup R2 rs) in
    last = after_rem (after_div rs) /\
    register_lookup _PC last = Ox"0000000000102A6C" /\
    uint (register_lookup R3 last) = u / 10 /\
    uint (register_lookup R1 last) = u mod 10.
Proof.
  intros P E T.
  assert (D := divide_loaded rs (after_div rs) P E T).
  assert (S : forall last, subtract_instr (after_div rs) last <->
    last = after_rem (after_div rs)).
  { intro last. apply subtract_loaded; unfold after_div,pc_next,divided,reset,clear_branch;
      simplify_regs; [rewrite P;reflexivity|exact E]. }
  split.
  - exists (after_rem (after_div rs)), (after_div rs).
    split; [apply D|apply S]; reflexivity.
  - intros last (mid&A&B) u. apply (divide_loaded _ _ P E T) in A. subst mid.
    apply S in B. subst last. split; [reflexivity|]. split.
    + unfold after_rem,after_div,pc_next,subtracted,divided,reset,clear_branch.
      simplify_regs. rewrite P. reflexivity.
    + assert (V : divide_pair (clear_branch rs) (pair_result (clear_branch rs))).
      { apply divide_pair_iff; unfold clear_branch; simplify_regs; auto. }
      assert (Enc : register_lookup __ThisInstrEnc (clear_branch rs) = __A64)
        by (unfold clear_branch; simplify_regs; exact E).
      assert (Ten : register_lookup R4 (clear_branch rs) = Ox"000000000000000A")
        by (unfold clear_branch; simplify_regs; exact T).
      assert (Clear : register_lookup __BranchTaken (clear_branch rs) = false)
        by (unfold clear_branch; simplify_regs; reflexivity).
      pose proof (divide_pair_values _ _ Enc Clear Ten V) as Values.
      cbv zeta in Values. unfold pair_result,pc_next,subtracted,divided,reset,clear_branch in Values.
      repeat first [rewrite register_lookup_set in Values | rewrite irrelevant_register_set in Values by reflexivity].
      unfold u,after_rem,after_div,pc_next,subtracted,divided,reset,clear_branch.
      simplify_regs. exact Values.
Qed.
Print Assumptions digit_pair_exact.
