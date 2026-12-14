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
Lemma allocate_word pc :
  __DecodeA64 pc (wrapper_word 21) = SEE_guard 20
    (undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
     execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 31 64
       (Ox"0000000000000040") 31 false true).
Proof. replace (wrapper_word 21) with (Ox"D10103FF" : mword 32) by reflexivity. chain. Qed.
Print Assumptions allocate_word.
Definition allocate_base (x:mword 64) :=
  fst (AddWithCarry x (not_vec (Ox"0000000000000040" : mword 64)) ('b"1" : mword 1)).
Definition allocated rs :=
  register_set SP_EL0 (allocate_base (register_lookup SP_EL0 rs)) (register_set SEE 20 (reset rs)).
Lemma allocate_step pc rs s :
  sp0 rs -> (sexec (reset rs) (__DecodeA64 pc (wrapper_word 21)) s tt <-> s = allocated rs).
Proof.
  unfold sp0. intro SP. rewrite allocate_word. unfold allocated,allocate_base,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions allocate_step.
Lemma allocate_safe pc rs :
  sp0 rs -> permitted (reset rs) (__DecodeA64 pc (wrapper_word 21)) restore_writes.
Proof. unfold sp0. intro SP. rewrite allocate_word. unfold reset,restore_writes. permit. Qed.
Print Assumptions allocate_safe.
