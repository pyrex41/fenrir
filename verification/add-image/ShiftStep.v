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
Require Import ShiftDecode.
Definition shifted_bit (x:mword 64) :=
  let w : mword 64 := Ox"FFFFFFFFFFFFFFFF" in
  let t : mword 64 := Ox"7FFFFFFFFFFFFFFF" in
  let bot := or_vec (and_vec (Zeros 64) (not_vec w)) (and_vec (ROR x 1) w) in
  or_vec (and_vec (Zeros 64) (not_vec t)) (and_vec bot t).
Definition shift_state rs :=
  register_set R0 (shifted_bit (register_lookup R0 rs))
    (register_set SEE 78 (reset rs)).
Lemma shift_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 27)) s tt <-> s = shift_state rs.
Proof.
  rewrite shift_decode. unfold shift_body,shift_state,shifted_bit,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions shift_step.
Lemma shift_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 27)) (page_writes (Name R0)).
Proof. rewrite shift_decode. unfold shift_body,reset,page_writes. permit. Qed.
Print Assumptions shift_safe.
