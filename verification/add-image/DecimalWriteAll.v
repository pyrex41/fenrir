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

Require Import DecimalWrite DecimalTotal StoreReturn SailFields ByteReply ScanReply SailAlignmentCheck.

Definition all_written rs ram s (m:Mon unit) :=
  completes (write_cursor (clear_guard rs) (previous_byte rs)) (update_byte ram rs)
    tt s ram m (cons (Name R5) nil)
    (cons (uint (previous_byte rs), uint (low_byte rs)) nil).

Lemma pending_complete rs ram d i :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  stage (all_written rs ram) rs (pending_byte rs d) (cons (Name InGuardedPage) nil).
Proof.
  intros Ready D L A.
  pose proof (result_store rs ram _ d (low_byte rs) i Ready D L A) as H.
  destruct (valid_fields _ (proj1 (ready_clear _ Ready))) as (_&_&(_&_&F)&_).
  unfold pending_byte,bind0.
  eapply stage_three; [exact H|].
  intros t rest (->&Store).
  destruct Store as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  assert (W:apply_write r ram = update_byte ram rs).
  { unfold apply_write,update_byte. rewrite Pa,Val,(proj2 (proj2 Addr)),octet_unsigned.
    reflexivity. }
  unfold all_written.
  assert (PA:uint (Interface.WriteReq.pa r : mword 56) = uint (previous_byte rs))
    by now rewrite Pa,(proj2 (proj2 Addr)).
  assert (VA:stdpp.bitvector.definitions.bv_unsigned (Interface.WriteReq.value r) = uint (low_byte rs))
    by now rewrite Val,octet_unsigned.
  rewrite <- PA, <- VA. apply Stored. intro b. rewrite W,Reply.
  remember (previous_byte rs) as p.
  replace (X_set 5 64 p) with ((write_reg R5 p : M unit)).
  2: { change ((write_reg R5 p : M unit) = write_reg R5 (zero_extend p 64)).
       rewrite zero_extend_64. reflexivity. }
  apply Changed. apply Read.
  assert (Idle:register_lookup SPESampleInFlight (register_set R5 p (clear_guard rs)) = false)
    by (simplify_regs;exact F).
  rewrite Idle. apply Finished.
Qed.

Lemma write_all_stage rs ram pc i :
  ready_at rs ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  stage (all_written (store_mark rs) ram) (reset rs)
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
  eapply pending_complete; [exact R|exact Kind|exact Bound|].
  unfold previous_byte,store_mark,mark_pair,reset. simplify_regs. exact Addr.
Qed.

Theorem write_all rs ram pc i :
  ready_at rs ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  completes (stored_state rs) (update_byte ram rs) tt (reset rs) ram
    (__DecodeA64 pc (decimal_word 30))
    (cons (Name SEE) (cons (Name InGuardedPage) (cons (Name R5) nil)))
    (cons (uint (previous_byte rs),uint (low_byte rs)) nil).
Proof.
  intros R L A. pose proof (write_all_stage rs ram pc i R L A) as Dec.
  assert (P : previous_byte (store_mark rs) = previous_byte rs)
    by (unfold previous_byte,store_mark,mark_pair,reset; simplify_regs; reflexivity).
  assert (V : low_byte (store_mark rs) = low_byte rs)
    by (unfold low_byte,store_mark,mark_pair,reset; simplify_regs; reflexivity).
  unfold stored_state,update_byte. rewrite <- P, <- V.
  eapply completes_stage with (before:=cons (Name SEE) (cons (Name InGuardedPage) nil)) (after:=cons (Name R5) nil); [exact Dec|].
  intros t rest K. exact K.
Qed.
Print Assumptions write_all.
