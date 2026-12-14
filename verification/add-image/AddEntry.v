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

Require Import EndWords.
Definition addition_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000102AD0")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102A48") (register_set SEE 68 (reset rs))))).
Lemma addition_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A44" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 19)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite add_call_word. unfold reset,call_writes. repeat check_write.
Qed.
Lemma addition_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A44" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 19)) s tt <-> s = addition_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (wrapper_word 19)) t tt -> t = addition_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite add_call_word. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (addition_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions addition_safe.
Print Assumptions addition_step.
