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
Definition setter_call_word : mword 32 := Ox"97FFFFB5".
Lemma setter_call_decode pc :
  __DecodeA64 pc setter_call_word = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"FFFFFFFFFFFFFED4")).
Proof. unfold setter_call_word. chain. Qed.
Print Assumptions setter_call_decode.
Definition setter_call_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"0000000000101D80")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000101EB0") (register_set SEE 68 (reset rs))))).
Lemma setter_call_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000101EAC" ->
  exact_writes (reset rs) (__DecodeA64 pc setter_call_word) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite setter_call_decode. unfold reset,call_writes. repeat check_write.
Qed.
Lemma setter_call_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000101EAC" ->
  (sexec (reset rs) (__DecodeA64 pc setter_call_word) s tt <-> s = setter_call_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc setter_call_word) t tt -> t = setter_call_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite setter_call_decode. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (setter_call_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions setter_call_safe.
Print Assumptions setter_call_step.
