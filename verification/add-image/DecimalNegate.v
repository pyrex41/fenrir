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
Require Import DecimalWords DecimalFetch.
Require DecimalLoaded.

Definition ge_zero rs :=
  let p := register_lookup PSTATE rs in eq_vec (ProcState_N p) (ProcState_V p).

Definition magnitude_state rs :=
  let x := register_lookup R0 rs in
  register_set R2 (if ge_zero rs then x else add_vec_int (not_vec x) 1)
    (register_set SEE 190 (reset rs)).

Lemma magnitude_safe pc rs :
  register_lookup SPESampleInFlight rs = false ->
  permitted (reset rs) (__DecodeA64 pc (decimal_word 26))
    (cons (Name SEE) (cons (Name R2) nil)).
Proof.
  intro SPE. rewrite magnitude_word. unfold reset.
  destruct (ge_zero rs) eqn:G; unfold ge_zero in G; permit.
Qed.

Lemma magnitude_step pc rs s :
  register_lookup SPESampleInFlight rs = false ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 26)) s tt <-> s = magnitude_state rs).
Proof.
  intro SPE. rewrite magnitude_word. unfold magnitude_state,reset.
  destruct (ge_zero rs) eqn:G; unfold ge_zero in G; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; finish_regs.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions magnitude_safe.
Print Assumptions magnitude_step.
