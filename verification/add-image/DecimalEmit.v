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

Definition emit_digit rs ram out last :=
  exists mid, digit_ascii rs mid /\ byte_step mid ram out last.

Lemma ascii_preserves rs mid :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  digit_ascii rs mid ->
  ready_at mid /\ register_lookup __ThisInstrEnc mid = __A64 /\
  register_lookup R5 mid = register_lookup R5 rs /\
  register_lookup R4 mid = register_lookup R4 rs /\
  register_lookup SP_EL0 mid = register_lookup SP_EL0 rs /\
    register_lookup R6 mid = register_lookup R6 rs.
Proof.
  intros R P E T (q&Pair&Step).
  destruct (proj2 (digit_pair_exact rs P E T) q Pair) as (State&PC&_).
  assert (Enc : register_lookup __ThisInstrEnc q = __A64).
  { rewrite State. unfold after_rem,after_div,pc_next,subtracted,divided,reset,clear_branch.
    simplify_regs. exact E. }
  apply (ascii_loaded _ _ PC Enc) in Step. rewrite Step,State.
  unfold ascii_next,ascii_state,after_rem,after_div,pc_next,subtracted,divided,reset,clear_branch.
  split; [preserve_ready;exact R|]. simplify_regs. auto 8.
Qed.

Theorem emit_digit_exact rs ram initial bs :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (List.length bs < 20)%nat ->
  suffix_frame initial ram buffer_end (uint (register_lookup R5 rs)) bs ->
  (exists out last, emit_digit rs ram out last) /\
  forall out last, emit_digit rs ram out last ->
    let u := uint (register_lookup R2 rs) in
    ready_at last /\ register_lookup _PC last = Ox"0000000000102A74" /\
    register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup R4 last = Ox"000000000000000A" /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
    register_lookup R6 last = register_lookup R6 rs /\
    uint (register_lookup R3 last) = u / 10 /\
    suffix_frame initial out buffer_end (uint (register_lookup R5 last))
      ((48 + u mod 10)::bs).
Proof.
  intros R P E T L Frame.
  destruct (digit_before_store rs P E T) as ((m&Run)&All).
  split.
  - destruct (ascii_preserves rs m R P E T Run) as (Ready&Enc&Cursor&_).
    destruct (All m Run) as (Fetch&_&_&Bound).
    rewrite <- Cursor in Frame.
    destruct (proj1 (byte_committed m initial ram bs Ready Enc Fetch L ltac:(lia) Frame))
      as (out&last&Write). exists out,last,m. auto.
  - intros out last (mid&A&W) u.
    destruct (ascii_preserves rs mid R P E T A) as (Ready&Enc&Cursor&Ten&Stack&Sign).
    destruct (All mid A) as (Fetch&Q&D&Bound).
    destruct (proj2 (digit_ascii_exact rs P E T) mid A) as (PC&_).
    rewrite <- Cursor in Frame.
    destruct (proj2 (byte_committed mid initial ram bs Ready Enc Fetch L ltac:(lia) Frame)
      out last W) as (->&Post).
    rewrite D in Post.
    unfold byte_next,pc_next,stored_state,write_cursor,clear_guard,store_mark,mark_pair,reset,clear_branch.
    split; [preserve_ready;exact Ready|].
    split; [simplify_regs;rewrite PC;reflexivity|].
    split; [simplify_regs;exact Enc|].
    split; [simplify_regs;now rewrite Ten|].
    split; [simplify_regs;exact Stack|].
    split; [simplify_regs;exact Sign|].
    split; [simplify_regs;exact Q|exact Post].
Qed.
Print Assumptions emit_digit_exact.
