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
Require Import ResultWords.
Definition result_reg rs :=
  register_set R0 (register_lookup SP_EL0 rs) (register_set SEE 18 (reset rs)).
Lemma result_reg_step pc rs s : sp0 rs ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 29)) s tt <-> s = result_reg rs).
Proof.
  unfold sp0. intro SP. rewrite result_address. unfold addi,result_reg,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. rewrite ?subrange_full_64, ?zero_extend_64.
    change (register_set R0 (adds_sum (register_lookup SP_EL0 rs) (Ox"0000000000000000")) (register_set SEE 18 (reset rs)) = result_reg rs).
    now rewrite plus_zero.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|]. rewrite ?subrange_full_64, ?zero_extend_64.
    change (register_set R0 (adds_sum (register_lookup SP_EL0 rs) (Ox"0000000000000000")) (register_set SEE 18 (reset rs)) = result_reg rs).
    now rewrite plus_zero.
Qed.
Lemma result_reg_safe pc rs : sp0 rs ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 29)) (page_writes (Name R0)).
Proof.
  unfold sp0. intro SP. rewrite result_address. unfold addi,reset,page_writes. repeat check_write.
Qed.
Lemma result_length_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 30)) s tt <->
  s = marked rs (Ox"0000000000000040").
Proof.
  rewrite result_size. unfold status,marked,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma result_length_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (wrapper_word 30)) mark_writes.
Proof. rewrite result_size. unfold status,reset,mark_writes. permit. Qed.
Definition result_console_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001022A0")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102A78") (register_set SEE 68 (reset rs))))).
Lemma result_console_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A74" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 31)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite result_call. unfold reset,call_writes. repeat check_write.
Qed.
Lemma result_console_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A74" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 31)) s tt <-> s = result_console_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (wrapper_word 31)) t tt -> t = result_console_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite result_call. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (result_console_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions result_reg_step.
Print Assumptions result_reg_safe.
Print Assumptions result_length_step.
Print Assumptions result_length_safe.
Print Assumptions result_console_safe.
Print Assumptions result_console_step.
