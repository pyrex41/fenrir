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
Require Import PrefixWords.
Definition prefix_reg rs :=
  register_set R0 (Ox"0000000000102ABC") (register_set SEE 34 (reset rs)).
Lemma prefix_reg_step pc rs s : register_lookup _PC rs = Ox"0000000000102A84" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 35)) s tt <-> s = prefix_reg rs).
Proof.
  intro PC. rewrite prefix_address. unfold prefix_adr,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma prefix_reg_safe pc rs : register_lookup _PC rs = Ox"0000000000102A84" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 35)) (page_writes (Name R0)).
Proof.
  intro PC. rewrite prefix_address. unfold prefix_adr,reset,page_writes. repeat check_write.
Qed.
Lemma size_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 36)) s tt <->
  s = marked rs (Ox"000000000000000F").
Proof.
  rewrite prefix_size. unfold status,marked,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma size_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 36)) mark_writes.
Proof. rewrite prefix_size. unfold status,reset,mark_writes. permit. Qed.
Definition console_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001022A0")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102A90") (register_set SEE 68 (reset rs))))).
Lemma console_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A8C" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 37)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite prefix_call. unfold reset,call_writes. repeat check_write.
Qed.
Lemma console_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A8C" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 37)) s tt <-> s = console_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (wrapper_word 37)) t tt -> t = console_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite prefix_call. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (console_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions prefix_reg_step.
Print Assumptions prefix_reg_safe.
Print Assumptions size_step.
Print Assumptions size_safe.
Print Assumptions console_safe.
Print Assumptions console_step.
