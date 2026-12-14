(* The decimal wrapper subtracts the number of written bytes from X1. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords.

Definition decimal_length_argument :=
  decode_sub_addsub_shift_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg
    ('b"00001") ('b"00001") ('b"000000") ('b"00101") ('b"00") ('b"0") ('b"1") ('b"1").

Lemma decimal_length_word pc :
  __DecodeA64 pc (decimal_word 37) = SEE_guard 16 decimal_length_argument.
Proof.
  replace (decimal_word 37) with (Ox"CB050021" : mword 32) by reflexivity.
  chain.
Qed.

Definition decimal_length_base (x y:mword 64) :=
  fst (AddWithCarry x (not_vec y) ('b"1" : mword 1)).

Definition decimal_length rs :=
  register_set R1
    (decimal_length_base (register_lookup R1 rs) (register_lookup R5 rs))
    (register_set SEE 16 (reset rs)).

Lemma decimal_length_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 37)) s tt <->
  s = decimal_length rs.
Proof.
  rewrite decimal_length_word.
  unfold decimal_length_argument,decimal_length,decimal_length_base,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.

Lemma decimal_length_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 37))
    (cons (Name SEE) (cons (Name R1) nil)).
Proof.
  rewrite decimal_length_word. unfold decimal_length_argument,reset. permit.
Qed.

Print Assumptions decimal_length_word.
Print Assumptions decimal_length_step.
Print Assumptions decimal_length_safe.
