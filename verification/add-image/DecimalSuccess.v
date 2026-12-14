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
Require Import Link CheckedAdd AddFlag DecimalDigits FrameBytes CallerRead SailReporter
  RuntimeReturn ResultFrame Segment SegmentBind SiteReady SiteWalk ClearValue
  DecimalCursor DecimalCount DecimalLoop DecimalInduction DecimalSelect DecimalEntry
  DecimalFormatted DecimalReturn DecimalObserve DecimalReleaseSteps DecimalReleasePath
  DecimalQuietWrapper.
Require DecimalApplication.

Definition zero_exit ram := quiet_wrapper (Ox"0000000000000000") ram.

Lemma release_success ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = resume_pc Number ->
  uint (sp rs) = uint caller_slot - 32 ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses regstate release_path (zero_exit ram) rs.
Proof.
  intros R E P S Link.
  assert (SP:sp0 rs) by exact (proj1 (proj1 (proj2 (proj1 R)))).
  eapply segment_map;[exact (release_progress rs SP (proj1 (proj1 (proj1 R))) P E)|].
  intros t ->. apply quiet_wrapper_ready.
  - unfold at_exit,after_zero,after_release,pc_next,to_exit,released,set_ClearValue,reset,clear_branch.
    preserve_ready. exact R.
  - expand_release. exact E.
  - unfold sp. expand_release. exact (limit_value _ S).
  - expand_release. reflexivity.
  - expand_release. reflexivity.
  - exact Link.
  - left. reflexivity.
Qed.

Definition delivered_zero write z initial (s:loop_state) :=
  let rs := fst s in let ram := snd s in
  send_ready z initial s /\
  (exists last out chunk, write_path write rs ram last out chunk) /\
  forall last out chunk, write_path write rs ram last out chunk ->
    chunk = decimal_output z /\ out = ram /\
    progresses regstate release_path (zero_exit out) last.

Definition finish_zero write z initial (s:loop_state) :=
  (exists out last, choose_sign (fst s) (snd s) out last) /\
  forall out last, choose_sign (fst s) (snd s) out last ->
    delivered_zero write z initial (last,out).

Theorem decimal_success write z rs ram :
  DecimalApplication.full_write write ->
  I64 z -> uint (register_lookup R0 rs) = z mod 18446744073709551616 ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A4C" ->
  register_lookup SP_EL0 rs = caller_slot ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  (exists first, enter_digits rs first) /\
  forall first, enter_digits rs first ->
    terminates loop_state body_step take_loop (finish_zero write z ram) (first,ram).
Proof.
  intros W I U R E P SP Link.
  destruct (formatter_from_success rs ram z I U R E P SP) as (Run&Every).
  split; [exact Run|]. intros first F.
  eapply continue_loop; [|exact (Every _ F)].
  intros s (Sign&After). split;[exact Sign|].
  intros out last H. pose proof (After out last H) as Ready.
  split;[exact Ready|]. destruct (write_exact write z ram last out W I Ready) as (Start&All).
  split;[exact Start|]. intros t final chunk Trace.
  destruct (All _ _ _ Trace) as (Rt&Et&Pt&St&Mem&Bytes).
  split;[exact Bytes|]. split;[exact Mem|]. apply release_success;try assumption.
  rewrite Mem. destruct Ready as (_&_&_&_&_&Outside). cbn [snd] in Outside.
  rewrite (load_above 8 out ram (uint caller_slot)); [exact Link| |lia].
  intros p Bound. apply Outside. now right.
Qed.
Print Assumptions decimal_success.
