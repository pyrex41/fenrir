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

Require Import CountStep.
Lemma index_word pc :
  __DecodeA64 pc (wrapper_word 25) = SEE_guard 20
    (undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
     execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 2 64
       (Ox"0000000000000001") 2 false true).
Proof. replace (wrapper_word 25) with (Ox"D1000442" : mword 32) by reflexivity. chain. Qed.
Print Assumptions index_word.

Definition indexed rs :=
  register_set R2 (fst (minus_one (register_lookup R2 rs))) (register_set SEE 20 (reset rs)).
Lemma index_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 25)) s tt <-> s = indexed rs.
Proof.
  rewrite index_word. unfold indexed,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. finish_regs.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.
Print Assumptions index_step.
Lemma index_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 25)) (page_writes (Name R2)).
Proof. rewrite index_word. unfold reset,page_writes. permit. Qed.
Print Assumptions index_safe.
