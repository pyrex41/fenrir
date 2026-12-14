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
Require Import DecimalWords DecimalFetch DecimalQuotient DecimalRemainder.

Lemma decimal_ascii_word pc :
  __DecodeA64 pc (decimal_word 29) = SEE_guard 18 (addi 1 (Ox"0000000000000030") 1).
Proof. replace (decimal_word 29) with (Ox"9100C021" : mword 32) by reflexivity. chain. Qed.

Definition ascii_state rs :=
  register_set R1 (adds_sum (register_lookup R1 rs) (Ox"0000000000000030"))
    (register_set SEE 18 (reset rs)).
Lemma ascii_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 29)) s tt <-> s = ascii_state rs.
Proof.
  rewrite decimal_ascii_word. unfold addi,ascii_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions ascii_step.
Lemma ascii_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 29)) (cons (Name SEE) (cons (Name R1) nil)).
Proof. rewrite decimal_ascii_word. unfold addi,reset. permit. Qed.
Print Assumptions ascii_safe.

Definition ascii_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R1) nil))) (decimal_word 29).
Definition ascii_next rs := pc_next (ascii_state (clear_branch rs)).

Lemma ascii_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A6C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (ascii_instr rs last <-> last = ascii_next rs).
Proof.
  intros P E. unfold ascii_instr.
  rewrite (decimal_fragment_step _ _ _ _ (ascii_state (clear_branch rs))).
  - unfold pc_after,ascii_next,ascii_state,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply ascii_safe.
  - intros pc s. apply ascii_step.
  - unfold ascii_state,reset,clear_branch. simplify_regs. exact E.
Qed.

Definition digit_ascii rs last :=
  exists mid, digit_pair rs mid /\ ascii_instr mid last.

Theorem digit_ascii_exact rs :
  register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (exists last, digit_ascii rs last) /\
  forall last, digit_ascii rs last ->
    let u := uint (register_lookup R2 rs) in
    register_lookup _PC last = Ox"0000000000102A70" /\
    uint (register_lookup R3 last) = u / 10 /\
    uint (register_lookup R1 last) = 48 + (u - u / 10 * 10).
Proof.
  intros P E T. destruct (digit_pair_exact rs P E T) as ((m&Run)&All).
  assert (A : forall mid last, digit_pair rs mid ->
    (ascii_instr mid last <-> last = ascii_next mid)).
  { intros mid last H. destruct (All mid H) as (State&PC&_).
    apply ascii_loaded; [exact PC|]. rewrite State.
    unfold after_rem,after_div,pc_next,subtracted,divided,reset,clear_branch.
    simplify_regs. exact E. }
  split.
  - exists (ascii_next m),m. split; [exact Run|apply (A m _ Run);reflexivity].
  - intros last (mid&Pair&Step) u.
    destruct (All mid Pair) as (_&PC&Q&R).
    apply (A mid last Pair) in Step. subst last.
    unfold ascii_next,pc_next,ascii_state,reset,clear_branch. simplify_regs.
    split; [rewrite PC;reflexivity|]. split; [exact Q|].
    rewrite chez_0014_sum, R. fold u.
    change ((u mod 10 + 48) mod 2^64 = 48 + (u - u/10 * 10)).
    pose proof (Z.mod_pos_bound u 10 ltac:(lia)).
    pose proof (Z.div_mod u 10 ltac:(lia)).
    rewrite Z.mod_small by lia. lia.
Qed.
Print Assumptions digit_ascii_exact.
