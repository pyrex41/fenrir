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
Require Import DecimalWrite DecimalFetch SailGuarded.
Require Import DecimalCommit DecimalQuotient DecimalRemainder DecimalAscii.
Require Import DecimalMinus.

Definition prefix_minus rs ram out last :=
  exists mid, decimal_minus_instr rs mid /\ byte_step mid ram out last.

Theorem prefix_minus_exact rs ram initial bs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A80" ->
  (List.length bs <= 19)%nat ->
  suffix_frame initial ram buffer_end (uint (register_lookup R5 rs)) bs ->
  (exists out last, prefix_minus rs ram out last) /\
  forall out last, prefix_minus rs ram out last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = Ox"0000000000102A88" /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    suffix_frame initial out buffer_end (uint (register_lookup R5 last)) (45::bs).
Proof.
  intros R E P L Frame. set (m := decimal_minus_next rs).
  assert (Ready : ready_at m).
  { unfold m,decimal_minus_next,pc_next,minus_state,reset,clear_branch. preserve_ready. exact R. }
  assert (Facts : register_lookup __ThisInstrEnc m = __A64 /\
    register_lookup _PC m = Ox"0000000000102A84" /\
    register_lookup R5 m = register_lookup R5 rs /\ uint (register_lookup R1 m) = 45).
  { unfold m,decimal_minus_next,pc_next,minus_state,reset,clear_branch.
    simplify_regs. rewrite E,P. repeat split; reflexivity. }
  destruct Facts as (Enc&PC&Cursor&Value). rewrite <- Cursor in Frame.
  destruct (byte_committed m initial ram bs Ready Enc (sign_store_fetch _ PC)
    ltac:(lia) ltac:(lia) Frame) as ((out&last&Store)&All).
  split.
  - exists out,last,m. split; [apply (decimal_minus_loaded _ _ P E);reflexivity|exact Store].
  - intros final t (mid&Move&Step). apply (decimal_minus_loaded _ _ P E) in Move. subst mid.
    destruct (All final t Step) as (->&Post). rewrite Value in Post.
    unfold byte_next,pc_next,stored_state,write_cursor,clear_guard,store_mark,mark_pair,reset,clear_branch.
    split; [preserve_ready;exact Ready|]. split; [simplify_regs;exact Enc|].
    split; [simplify_regs;rewrite PC;reflexivity|].
    split; [unfold m,decimal_minus_next,pc_next,minus_state,reset,clear_branch; simplify_regs;reflexivity|exact Post].
Qed.
Print Assumptions prefix_minus_exact.
