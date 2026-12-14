(* The decimal formatter's TBZ X6,#63 at wrapper index 33. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z
  bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalFetch DecimalWrapper FormatBranch.

Require Import DecimalTestFields.
Definition send_unsigned (x:mword 64) :=
  eq_vec (vec_of_bits (cons (access_vec_dec
    (autocast (T:=mword) (subrange_vec_dec x (64 - 1) 0) : mword 64) 63) nil) : mword 1)
    ('b"0").

Definition decimal_sign_result (again:bool) rs :=
  let r := register_set SEE 1010 (reset rs) in
  if again then
    register_set __BranchTaken true
    (register_set _PC (Ox"0000000000102A88")
    (register_set Branchtypetaken BranchType_DIR r))
  else r.

Lemma decimal_sign_safe pc rs (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A7C" ->
  send_unsigned (register_lookup R6 rs) = again ->
  exact_writes (reset rs) (__DecodeA64 pc (decimal_word 33))
    (if again then report_writes else cons (Name SEE) nil).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite test_fields. unfold reset,report_writes. unfold send_unsigned in Test.
  destruct again; do 3 check_write.
  all: sx_cbn; sx_rw; sx_cbn; repeat check_write.
Qed.

Lemma decimal_sign_step pc rs s (again:bool) :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A7C" ->
  send_unsigned (register_lookup R6 rs) = again ->
  (sexec (reset rs) (__DecodeA64 pc (decimal_word 33)) s tt <-> s = decimal_sign_result again rs).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC Test.
  rewrite test_fields. unfold reset. unfold send_unsigned in Test.
  destruct again; split.
  1,3: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions decimal_sign_safe.
Print Assumptions decimal_sign_step.

Definition decimal_sign_instr rs last :=
  let again := send_unsigned (register_lookup R6 rs) in
  decimal_fragment (strict (if again then report_writes else cons (Name SEE) nil))
    (decimal_word 33) rs last.

Lemma decimal_sign_loaded rs last :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102A7C" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_sign_instr rs last <->
    last = pc_after (decimal_sign_result (send_unsigned (register_lookup R6 rs))
      (clear_branch rs))).
Proof.
  intros U P E. unfold decimal_sign_instr. apply decimal_fragment_step.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply decimal_sign_safe; unfold clear_branch,user_branch; simplify_regs; auto.
  - intros pc s. apply decimal_sign_step; unfold clear_branch,user_branch; simplify_regs; auto.
  - destruct (send_unsigned _); unfold decimal_sign_result,reset,clear_branch; simplify_regs; exact E.
Qed.
Print Assumptions decimal_sign_loaded.
