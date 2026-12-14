(* Save the sign bit carried in X0 before the decimal digit loop. *)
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

Definition decimal_save_sign_argument :=
  undefined_bool tt >>= fun _ : bool =>
  undefined_LogicalOp tt >>= fun _ : LogicalOp =>
  DecodeShift ('b"00") >>= fun shift_type : ShiftType =>
  execute_aarch64_instrs_integer_logical_shiftedreg
    6 64 false 0 31 LogicalOp_ORR false 0 shift_type.

Lemma decimal_save_sign_word pc :
  __DecodeA64 pc (decimal_word 24) = SEE_guard 55 decimal_save_sign_argument.
Proof.
  replace (decimal_word 24) with (Ox"AA0003E6" : mword 32) by reflexivity. chain.
Qed.

Require Import DecimalMove.

Definition decimal_saved_sign rs :=
  register_set R6 (register_lookup R0 rs)
    (register_set SEE 55 (reset rs)).

Lemma decimal_save_sign_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 24)) s tt <->
  s = decimal_saved_sign rs.
Proof.
  rewrite decimal_save_sign_word.
  unfold decimal_save_sign_argument,decimal_saved_sign,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. decimal_move_equal.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|decimal_move_equal].
Qed.

Definition decimal_save_sign_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R6) nil))) (decimal_word 24).

Definition decimal_save_sign_next rs := pc_next (decimal_saved_sign (clear_branch rs)).

Lemma decimal_save_sign_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102A58" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_save_sign_instr rs last <-> last = decimal_save_sign_next rs).
Proof.
  intros P E. unfold decimal_save_sign_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_saved_sign (clear_branch rs))).
  - unfold pc_after,decimal_save_sign_next,decimal_saved_sign,reset,clear_branch.
    simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. rewrite decimal_save_sign_word.
    unfold decimal_save_sign_argument,reset,ranged. permit.
  - intros pc s. apply decimal_save_sign_step.
  - unfold decimal_saved_sign,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_save_sign_word.
Print Assumptions decimal_save_sign_step.
Print Assumptions decimal_save_sign_loaded.
