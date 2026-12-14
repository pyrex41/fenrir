(* Decimal wrapper word 39 calls the Solo5 console at the fixed console
   entry.  The return link is the next decimal image instruction. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget
  SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import SailSite DecimalWords DecimalFetch DecimalWrapper.

Lemma decimal_console_word pc :
  __DecodeA64 pc (decimal_word 39) =
  SEE_guard 68
    (execute_aarch64_instrs_branch_unconditional_immediate
      BranchType_DIRCALL (Ox"FFFFFFFFFFFFF80C")).
Proof.
  replace (decimal_word 39) with (Ox"97FFFE03" : mword 32) by reflexivity.
  chain.
Qed.
Print Assumptions decimal_console_word.

Definition decimal_console_state rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001022A0")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102A98")
  (register_set SEE 68 (reset rs))))).

Definition decimal_console_instr :=
  decimal_fragment (strict call_writes) (decimal_word 39).

Lemma decimal_console_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A94" ->
  exact_writes (reset rs) (__DecodeA64 pc (decimal_word 39)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite decimal_console_word. unfold reset,call_writes. repeat check_write.
Qed.

Lemma decimal_console_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A94" ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 39)) s tt <->
   s = decimal_console_state rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (decimal_word 39)) t tt ->
    t = decimal_console_state rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite decimal_console_word. unfold reset. intro H. sx_bwd H.
    destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (decimal_console_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions decimal_console_safe.
Print Assumptions decimal_console_step.

Lemma decimal_console_loaded rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000102A94" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_console_instr rs last <->
   last = decimal_console_state (clear_branch rs)).
Proof.
  intros D P E. unfold decimal_console_instr.
  rewrite (decimal_fragment_step _ _ _ _
    (decimal_console_state (clear_branch rs))).
  - unfold pc_after,decimal_console_state,reset,clear_branch.
    simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_console_safe;
    unfold direct,user_branch,clear_branch; simplify_regs; assumption.
  - intros pc s. apply decimal_console_step;
    unfold direct,user_branch,clear_branch; simplify_regs; assumption.
  - unfold decimal_console_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions decimal_console_loaded.
