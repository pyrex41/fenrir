(* Establish the decimal formatter's fixed divisor in R4. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_quots
  bv_modu bv_divs bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords.

Lemma decode_DecimalTen pc : __DecodeA64 pc (decimal_word 23) =
  SEE_guard 698 (undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
    execute_aarch64_instrs_integer_ins_ext_insert_movewide 4 64 (Ox"000A") MoveWideOp_Z 0).
Proof.
  replace (decimal_word 23) with (Ox"D2800144" : mword 32) by reflexivity. chain.
Qed.

Definition set_DecimalTen rs :=
  register_set R4 (Ox"000000000000000A") (register_set SEE 698 (reset rs)).

Lemma step_DecimalTen pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 23)) s tt <->
  s = set_DecimalTen rs.
Proof.
  rewrite decode_DecimalTen. unfold set_DecimalTen,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma safe_DecimalTen pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 23)) (cons (Name SEE) (cons (Name R4) nil)).
Proof. rewrite decode_DecimalTen. unfold reset. permit. Qed.

Print Assumptions decode_DecimalTen.
Print Assumptions step_DecimalTen.
Print Assumptions safe_DecimalTen.
