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

Require Import AppendWord.
Definition appended rs :=
  register_set R0 (or_vec (register_lookup R4 rs) (shiftl (register_lookup R0 rs) 1))
    (register_set SEE 55 (reset rs)).
Ltac append_equal := rewrite ?subrange_full_64, ?zero_extend_64; reflexivity.
Lemma append_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 11)) s tt <-> s = appended rs.
Proof.
  rewrite append_word. unfold appended,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. append_equal.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|append_equal].
Qed.
Lemma append_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 11)) (page_writes (Name R0)).
Proof. rewrite append_word. unfold reset,page_writes. permit. Qed.
Print Assumptions append_step.
Print Assumptions append_safe.
