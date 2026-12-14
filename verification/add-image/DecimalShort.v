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

Require Import DecimalSuccess DecimalSend DecimalWriteRequest DecimalHostReply DecimalSendPayload DecimalFrame.

(* Changing only the response preserves the request and both return paths.
   This is a conditional counterexample for hosts outside full_write. *)
Lemma alternate_reply write ram w t out n chunk k :
  console_reply write ram w t out n chunk ->
  I64 k -> k < n ->
  console_reply (fun _ _ => k) ram w (reply_state w k) ram k
    (accepted_chunk (requested_bytes ram w) k).
Proof.
  intros H I L. destruct H. constructor; try assumption; try reflexivity; lia.
Qed.

Theorem short_zero_exit z initial rs ram k :
  I64 z -> send_ready z initial (rs,ram) ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  I64 k -> k < Z.of_nat (List.length (decimal_output z)) ->
  exists last chunk,
    write_path (fun _ _ => k) rs ram last ram chunk /\
    chunk <> decimal_output z /\
    progresses regstate release_path (zero_exit ram) last.
Proof.
  intros I Ready Link Ik Short.
  destruct (request_exact z initial rs ram I Ready) as ((w&Q)&All).
  destruct (All _ Q) as (R&E&LR&S&Bytes&Sent&Partial).
  destruct DecimalApplication.host_exists as (host&Full).
  destruct (proj1 (Sent host Full)) as (t&H).
  pose proof (alternate_reply _ _ _ _ _ _ _ k H Ik Short) as Reply.
  pose proof (Partial _ _ _ _ _ Reply Short) as Wrong.
  assert (PC:register_lookup _PC w = Ox"0000000000102990") by (inversion H;assumption).
  set (u := reply_state w k).
  assert (Ru:ready_at u) by (unfold u,reply_state,pc_next;preserve_ready;exact R).
  assert (Eu:register_lookup __ThisInstrEnc u = __A64)
    by (unfold u,reply_state,pc_next;simplify_regs;exact E).
  assert (Pu:register_lookup _PC u = Ox"0000000000102994")
    by (unfold u,reply_state,pc_next;simplify_regs;rewrite PC;reflexivity).
  assert (Lu:register_lookup R30 u = resume_pc Number)
    by (unfold u,reply_state,pc_next;simplify_regs;exact LR).
  exists (console_back Number (clear_branch u)), (accepted_chunk (requested_bytes ram w) k).
  split.
  - exists w,k,u. split;[exact Q|]. split;[exact Reply|].
    apply (console_return_iff Number _ _ (proj1 (proj1 Ru)) Lu Pu Eu). reflexivity.
  - split;[exact Wrong|]. apply release_success;[| | | |exact Link].
    + unfold console_back,reset,clear_branch. preserve_ready. exact Ru.
    + unfold console_back,reset,clear_branch. simplify_regs. exact Eu.
    + unfold console_back,reset,clear_branch. simplify_regs. reflexivity.
    + unfold console_back,reset,clear_branch,sp,u,reply_state,pc_next. simplify_regs. exact S.
Qed.
Print Assumptions short_zero_exit.
