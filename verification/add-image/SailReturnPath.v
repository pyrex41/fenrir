Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailCall SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Definition marked rs (v:mword 64) := register_set R1 v (register_set SEE 698 (reset rs)).

Lemma mark_ok pc rs s :
  sexec (reset rs) (__DecodeA64 pc (at_body 6)) s tt <->
  s = marked rs (Ox"0000000000000000").
Proof.
  rewrite set_zero. unfold status,marked,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma mark_fail pc rs s :
  sexec (reset rs) (__DecodeA64 pc (at_body 4)) s tt <->
  s = marked rs (Ox"0000000000000001").
Proof.
  rewrite set_one. unfold status,marked,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Definition returned rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000102A48")
  (register_set Branchtypetaken BranchType_RET
  (register_set BTypeNext ('b"00") (register_set SEE 94 (reset rs))))).
Definition ordinary rs :=
  user_branch rs /\ vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_GCS) = false /\
  register_lookup R30 rs = Ox"0000000000102A48".

Lemma returns_ok pc rs s :
  ordinary rs ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 7)) s tt <-> s = returned rs).
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS&LR).
  rewrite (proj1 (returns pc)). unfold ret_tree,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
