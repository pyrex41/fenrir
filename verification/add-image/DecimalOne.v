(* Decimal overflow return status: word 54 establishes X0 = 1. *)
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
Require Import SailSite SailGuarded DecimalWords DecimalFetch.

Lemma decimal_one_word pc :
  __DecodeA64 pc (decimal_word 54) =
  SEE_guard 698 (undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
    execute_aarch64_instrs_integer_ins_ext_insert_movewide 0 64
      (Ox"0001") MoveWideOp_Z 0).
Proof.
  replace (decimal_word 54) with (Ox"D2800020" : mword 32) by reflexivity. chain.
Qed.

Definition decimal_one_state rs :=
  register_set R0 (Ox"0000000000000001")
    (register_set SEE 698 (reset rs)).

Lemma decimal_one_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (decimal_word 54)) s tt <->
  s = decimal_one_state rs.
Proof.
  rewrite decimal_one_word. unfold decimal_one_state,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma decimal_one_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (decimal_word 54))
    (page_writes (Name R0)).
Proof. rewrite decimal_one_word. unfold reset,page_writes. permit. Qed.

Definition decimal_one_instr := decimal_fragment
  (ranged (cons (Name SEE) (cons (Name R0) nil))) (decimal_word 54).
Definition decimal_one_next rs := pc_next (decimal_one_state (clear_branch rs)).

Lemma decimal_one_loaded rs last :
  register_lookup _PC rs = Ox"0000000000102AD0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_one_instr rs last <-> last = decimal_one_next rs).
Proof.
  intros P E. unfold decimal_one_instr.
  rewrite (decimal_fragment_step _ _ _ _ (decimal_one_state (clear_branch rs))).
  - unfold pc_after,decimal_one_next,decimal_one_state,reset,clear_branch.
    simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_one_safe.
  - intros pc s. apply decimal_one_step.
  - unfold decimal_one_state,reset,clear_branch. simplify_regs. exact E.
Qed.

Print Assumptions decimal_one_word.
Print Assumptions decimal_one_step.
Print Assumptions decimal_one_safe.
Print Assumptions decimal_one_loaded.
