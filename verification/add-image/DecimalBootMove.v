(* Toy compiled startup's final move, at PC 0x1000e8:
   mov x0,x20 (AA1403E0). *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget
  SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.

Definition decimal_boot_move_word : mword 32 := Ox"AA1403E0".

Definition decimal_boot_move_argument :=
  undefined_bool tt >>= fun _ : bool =>
  undefined_LogicalOp tt >>= fun _ : LogicalOp =>
  DecodeShift ('b"00") >>= fun shift_type : ShiftType =>
  execute_aarch64_instrs_integer_logical_shiftedreg
    0 64 false 20 31 LogicalOp_ORR false 0 shift_type.

Lemma decimal_boot_move_decode pc :
  __DecodeA64 pc decimal_boot_move_word =
  SEE_guard 55 decimal_boot_move_argument.
Proof.
  unfold decimal_boot_move_word.
  chain.
Qed.

Definition decimal_boot_move_state rs :=
  register_set R0 (register_lookup R20 rs)
    (register_set SEE 55 (reset rs)).

Lemma decimal_boot_move_zero (x:mword 64) :
  or_vec (Zeros 64) x = x.
Proof. change (bv_or (Zeros 64) x = x). apply bv_or_0_l. reflexivity. Qed.

Ltac decimal_boot_move_equal :=
  rewrite ?subrange_full_64, ?shiftl_0_64, ?decimal_boot_move_zero,
    ?zero_extend_64; reflexivity.

Lemma decimal_boot_move_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc decimal_boot_move_word) s tt <->
  s = decimal_boot_move_state rs.
Proof.
  rewrite decimal_boot_move_decode.
  unfold decimal_boot_move_argument,decimal_boot_move_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. decimal_boot_move_equal.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|decimal_boot_move_equal].
Qed.

Require Import DecimalFetch.
Definition decimal_boot_move_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R0) nil))) decimal_boot_move_word.

Definition decimal_boot_move_next rs := pc_next (decimal_boot_move_state (clear_branch rs)).

Lemma decimal_boot_move_loaded rs last :
  register_lookup _PC rs = Ox"00000000001000E8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_boot_move_instr rs last <-> last = decimal_boot_move_next rs).
Proof.
  intros P E. unfold decimal_boot_move_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_boot_move_state (clear_branch rs))).
  - unfold pc_after,decimal_boot_move_next,decimal_boot_move_state,reset,clear_branch.
    simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. rewrite decimal_boot_move_decode.
    unfold decimal_boot_move_argument,reset,ranged. permit.
  - intros pc s. apply decimal_boot_move_step.
  - unfold decimal_boot_move_state,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_boot_move_decode.
Print Assumptions decimal_boot_move_step.
Print Assumptions decimal_boot_move_loaded.
