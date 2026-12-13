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

(* The counter includes the zero byte. The host request excludes it. *)
Lemma trim_word pc :
  __DecodeA64 pc (wrapper_word 44) = SEE_guard 20
    (undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
     execute_aarch64_instrs_integer_arithmetic_add_sub_immediate 1 64
       (Ox"0000000000000001") 1 false true).
Proof. replace (wrapper_word 44) with (Ox"D1000421" : mword 32) by reflexivity. chain. Qed.

Definition trimmed rs :=
  register_set R1 (Ox"000000000000002E") (register_set SEE 20 (reset rs)).

Lemma trim_step pc rs s :
  register_lookup R1 rs = Ox"000000000000002F" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 44)) s tt <-> s = trimmed rs).
Proof.
  intro Count. rewrite trim_word. unfold reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma trim_safe pc rs :
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 44)) (page_writes (Name R1)).
Proof. rewrite trim_word. unfold reset,page_writes. repeat check_write. Qed.
Print Assumptions trim_word.
Print Assumptions trim_step.
Print Assumptions trim_safe.
