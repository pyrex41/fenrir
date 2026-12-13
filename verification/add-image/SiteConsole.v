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
Lemma site_call_word pc :
  __DecodeA64 pc (wrapper_word 45) = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"FFFFFFFFFFFFF7F4")).
Proof. replace (wrapper_word 45) with (Ox"97FFFDFD" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Definition site_console_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001022A0")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102AB0") (register_set SEE 68 (reset rs))))).
Lemma site_console_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AAC" ->
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 45)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite site_call_word. unfold reset,call_writes. repeat check_write.
Qed.
Lemma site_console_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AAC" ->
  (sexec (reset rs) (__DecodeA64 pc (wrapper_word 45)) s tt <-> s = site_console_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (wrapper_word 45)) t tt -> t = site_console_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite site_call_word. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (site_console_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.

Definition second_console rs last := fragment (strict call_writes) (wrapper_word 45) rs last.
Lemma second_console_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AAC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (second_console rs last <-> last = site_console_state (clear_branch rs)).
Proof.
  intros D P E. unfold second_console.
  rewrite (fragment_step _ _ _ _ (site_console_state (clear_branch rs))).
  - unfold pc_after,site_console_state. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply site_console_safe;unfold direct,user_branch,clear_branch;simplify_regs;assumption.
  - intros pc s. apply site_console_step;unfold direct,user_branch,clear_branch;simplify_regs;assumption.
  - unfold site_console_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions site_call_word.
Print Assumptions site_console_safe.
Print Assumptions site_console_step.
Print Assumptions second_console_iff.
