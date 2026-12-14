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
Require Import DecimalWords DecimalFetch SailSite.

Lemma dispatch_word pc :
  __DecodeA64 pc (decimal_word 20) =
  SEE_guard 117 (execute_aarch64_instrs_branch_conditional_compare
    64 false (Ox"000000000000005C") 1).
Proof.
  replace (decimal_word 20) with (Ox"B50002E1":mword 32) by reflexivity. chain.
Qed.

Definition dispatch_state (bad:bool) rs :=
  let r := register_set SEE 117 (reset rs) in
  if bad then register_set __BranchTaken true
    (register_set _PC (Ox"0000000000102AA4")
      (register_set Branchtypetaken BranchType_DIR r)) else r.
Definition error_word (bad:bool) : mword 64 :=
  if bad then Ox"0000000000000001" else Ox"0000000000000000".
Definition dispatch_writes (bad:bool) := if bad then report_writes else cons (Name SEE) nil.

Lemma dispatch_safe pc rs bad :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = error_word bad ->
  exact_writes (reset rs) (__DecodeA64 pc (decimal_word 20)) (dispatch_writes bad).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Flag.
  rewrite dispatch_word. unfold reset,dispatch_writes,report_writes.
  destruct bad; cbn [error_word] in Flag; repeat check_write.
Qed.

Lemma dispatch_step pc rs bad s :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = error_word bad ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 20)) s tt <->
   s = dispatch_state bad rs).
Proof.
  intros D P F.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (decimal_word 20)) t tt ->
    t = dispatch_state bad rs).
  { intros t H. destruct D as (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI).
    rewrite dispatch_word in H. unfold reset in H.
    destruct bad; cbn [error_word] in F; sx_bwd H;destruct H as [-> _];reflexivity. }
  split;[apply U|]. intro S.
  destruct (exact_progress _ _ _ _ (dispatch_safe pc rs bad D P F)) as (t&[]&H).
  rewrite S, <- (U _ H). exact H.
Qed.

Definition dispatch rs last :=
  decimal_fragment (strict (dispatch_writes (negb (Z.eqb (uint (register_lookup R1 rs)) 0))))
    (decimal_word 20) rs last.

Lemma dispatch_loaded rs bad last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = error_word bad ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (dispatch rs last <-> last = pc_after (dispatch_state bad (clear_branch rs))).
Proof.
  intros D P F E. unfold dispatch. rewrite F.
  replace (negb (uint (error_word bad) =? 0)) with bad by (destruct bad;reflexivity).
  apply decimal_fragment_step.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply dispatch_safe;unfold user_branch,clear_branch;simplify_regs;assumption.
  - intros pc s. apply dispatch_step;unfold user_branch,clear_branch;simplify_regs;assumption.
  - destruct bad;unfold dispatch_state,reset,clear_branch;simplify_regs;exact E.
Qed.
Print Assumptions dispatch_loaded.
