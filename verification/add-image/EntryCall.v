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
Definition startup_word : mword 32 := Ox"94000A43".
Lemma startup_decode pc :
  __DecodeA64 pc startup_word = SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate BranchType_DIRCALL (Ox"000000000000290C")).
Proof. replace startup_word with (Ox"94000A43" : mword 32) by (vm_compute;reflexivity). chain. Qed.
Definition startup_call_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001029F8")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"00000000001000F0") (register_set SEE 68 (reset rs))))).
Lemma startup_call_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"00000000001000EC" ->
  exact_writes (reset rs) (__DecodeA64 pc startup_word) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite startup_decode. unfold reset,call_writes. repeat check_write.
Qed.
Lemma startup_call_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"00000000001000EC" ->
  (sexec (reset rs) (__DecodeA64 pc startup_word) s tt <-> s = startup_call_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc startup_word) t tt -> t = startup_call_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite startup_decode. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (startup_call_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.

Definition call_wrapper rs last := fragment (strict call_writes) startup_word rs last.
Lemma call_wrapper_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"00000000001000EC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (call_wrapper rs last <-> last = startup_call_state (clear_branch rs)).
Proof.
  intros D P E. unfold call_wrapper.
  rewrite (fragment_step _ _ _ _ (startup_call_state (clear_branch rs))).
  - unfold pc_after,startup_call_state. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply startup_call_safe;unfold direct,user_branch,clear_branch;simplify_regs;assumption.
  - intros pc s. apply startup_call_step;unfold direct,user_branch,clear_branch;simplify_regs;assumption.
  - unfold startup_call_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions startup_decode.
Print Assumptions startup_call_safe.
Print Assumptions startup_call_step.
Print Assumptions call_wrapper_iff.
