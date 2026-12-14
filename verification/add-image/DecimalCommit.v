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

Local Opaque __DecodeA64 decimal_word decimal_fetch.
Definition buffer_end := result_base + 64.
Definition byte_step rs ram out last :=
  decimal_fetch rs (decimal_word 30) /\ exists start t,
  sexec rs (write_reg __BranchTaken false) start tt /\
  output_run ram (reset start)
    (__DecodeA64 (uint (register_lookup _PC rs)) (decimal_word 30)) out t tt /\
  increment t last.
Definition byte_next rs := pc_next (stored_state (clear_branch rs)).

Lemma byte_step_exact rs ram out last :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  decimal_fetch rs (decimal_word 30) ->
  result_base < uint (register_lookup R5 rs) <= buffer_end ->
  (byte_step rs ram out last <-> last = byte_next rs /\ out = update_byte ram rs).
Proof.
  intros R E Fetch Range.
  assert (B : 0 <= result_base) by (vm_compute;congruence).
  unfold buffer_end in Range.
  set (i := Z.to_nat (uint (register_lookup R5 rs) - 1 - result_base)).
  assert (L : (i < 64)%nat) by (unfold i;lia).
  assert (P : uint (previous_byte (clear_branch rs)) = result_base + Z.of_nat i).
  { rewrite cursor_decrement; unfold clear_branch,i; simplify_regs; lia. }
  assert (Ready:ready_at (clear_branch rs)) by (unfold clear_branch;preserve_ready;exact R).
  assert (Enc:register_lookup __ThisInstrEnc (stored_state (clear_branch rs)) = __A64)
    by (unfold stored_state,write_cursor,clear_guard,store_mark,mark_pair,reset,clear_branch;
        simplify_regs;exact E).
  assert (PC : pc_after (stored_state (clear_branch rs)) = byte_next rs).
  { unfold pc_after,byte_next,stored_state,write_cursor,clear_guard,store_mark,mark_pair,reset,clear_branch.
    simplify_regs. reflexivity. }
  assert (M : update_byte ram (clear_branch rs) = update_byte ram rs)
    by (unfold update_byte,previous_byte,low_byte,clear_branch; simplify_regs;reflexivity).
  split.
  - intros (_&start&t&C&Run&Next). apply clear_step in C. subst start.
    pose proof (proj1 (decimal_write_exact (clear_branch rs) ram (uint (register_lookup _PC rs)) i out t Ready L P) Run) as W. clear Run.
    destruct W as (->&->). rewrite M. split; [|reflexivity].
    apply (move_pc _ _ Enc) in Next. now rewrite PC in Next.
  - intros (->&->). split; [exact Fetch|].
    exists (clear_branch rs), (stored_state (clear_branch rs)).
    split; [apply clear_step;reflexivity|]. split.
    + apply (proj2 (decimal_write_exact (clear_branch rs) ram (uint (register_lookup _PC rs))
        i (update_byte ram rs) (stored_state (clear_branch rs)) Ready L P)).
      split; [reflexivity|symmetry;exact M].
    + apply (move_pc _ _ Enc). symmetry. exact PC.
Qed.

Theorem byte_committed rs initial ram bs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  decimal_fetch rs (decimal_word 30) ->
  (List.length bs < 20)%nat ->
  0 <= uint (register_lookup R1 rs) < 256 ->
  suffix_frame initial ram buffer_end (uint (register_lookup R5 rs)) bs ->
  (exists out last, byte_step rs ram out last) /\
  forall out last, byte_step rs ram out last ->
    last = byte_next rs /\
    suffix_frame initial out buffer_end (uint (register_lookup R5 last))
      (uint (register_lookup R1 rs)::bs).
Proof.
  intros R E Fetch Bound D Frame.
  assert (Range : result_base < uint (register_lookup R5 rs) <= buffer_end).
  { pose proof (proj1 Frame) as H. unfold buffer_end in *. lia. }
  split.
  - exists (update_byte ram rs), (byte_next rs).
    apply (byte_step_exact _ _ _ _ R E Fetch Range). auto.
  - intros out last Run. apply (byte_step_exact _ _ _ _ R E Fetch Range) in Run.
    destruct Run as (->&->). split; [reflexivity|].
    assert (C : register_lookup R5 (byte_next rs) = previous_byte rs)
      by (unfold byte_next,pc_next,stored_state,write_cursor,previous_byte,clear_branch;
          simplify_regs; reflexivity).
    rewrite C. unfold update_byte. rewrite (cursor_decrement rs), (low_byte_exact rs D).
    + pose proof (prepend_byte initial ram buffer_end _ bs _ D Frame) as H.
      cbn [store] in H. rewrite Z.mod_small in H by exact D. exact H.
    + assert (0 <= result_base) by (vm_compute;congruence). lia.
Qed.
Print Assumptions byte_committed.
