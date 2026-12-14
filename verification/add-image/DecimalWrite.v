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
Require Import DecimalWords DecimalStore DecimalIssue DecimalReply DecimalByte
  DecimalFrame FrameBytes SailStage SailStackRequests SailParameters
  SiteWalk SiteReady ResultStore OutputRun ByteWrite.

Definition store_mark rs := mark_pair 650 rs.

Lemma decimal_write_stage rs ram pc i :
  ready_at rs ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  stage (written (store_mark rs) ram) (reset rs)
    (__DecodeA64 pc (decimal_word 30)) (cons (Name SEE) (cons (Name InGuardedPage) nil)).
Proof.
  intros Ready Bound Addr. rewrite store_word. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset; rewrite register_lookup_set; reflexivity).
  rewrite G. apply Update.
  assert (R:ready_at (store_mark rs))
    by (unfold store_mark,mark_pair,reset;preserve_ready; exact Ready).
  destruct (proj1 R) as (D&_&L&_).
  eapply stage_then with (before:=nil) (after:=cons (Name InGuardedPage) nil);
    [exact (issue_byte _ (proj1 D) L)|].
  intros t m (->&d&Kind&->).
  eapply pending_exact; [exact R|exact Kind|exact Bound|].
  unfold previous_byte,store_mark,mark_pair,reset. simplify_regs. exact Addr.
Qed.

Definition stored_state rs :=
  write_cursor (clear_guard (store_mark rs)) (previous_byte rs).

Theorem decimal_write_exact rs ram pc i out last :
  ready_at rs ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  (output_run ram (reset rs) (__DecodeA64 pc (decimal_word 30)) out last tt <->
   last = stored_state rs /\ out = update_byte ram rs).
Proof.
  intros R L A. pose proof (decimal_write_stage rs ram pc i R L A) as Dec.
  assert (P : previous_byte (store_mark rs) = previous_byte rs)
    by (unfold previous_byte,store_mark,mark_pair,reset; simplify_regs; reflexivity).
  assert (V : low_byte (store_mark rs) = low_byte rs)
    by (unfold low_byte,store_mark,mark_pair,reset; simplify_regs; reflexivity).
  unfold stored_state,update_byte. rewrite <- P, <- V.
  split.
  - intro H. destruct (output_only _ _ _ _ _ _ _ _ _ Dec H) as (t&m&(->&K)&Run).
    now apply K.
  - intro H. eapply output_stage; [exact Dec|]. intros t m (->&K). apply K. exact H.
Qed.
Print Assumptions decimal_write_exact.
