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
Require Import Link CheckedAdd AddFlag DecimalDigits DecimalFrame DecimalCommit
  DecimalFormatted DecimalArguments DecimalPayload DecimalConsoleCall DecimalWriteRequest
  DecimalHostReply DecimalSendPayload SiteReady SiteWalk CallerRead ResultStore SailReporter.
Require DecimalApplication.

Definition start_console rs c :=
  exists a, arguments rs a /\ decimal_console_instr a c.

Lemma ready_console z initial rs ram :
  I64 z -> send_ready z initial (rs,ram) ->
  (exists c, start_console rs c) /\
  forall c, start_console rs c ->
    payload_ready ram (decimal_output z) c /\
    register_lookup R30 c = Ox"0000000000102A98" /\
    uint (sp c) = uint caller_slot - 32.
Proof.
  intros I (R&E&P&S&Frame&_). cbn [fst snd] in *.
  pose proof (decimal_output_length z I) as L.
  pose proof (proj1 Frame) as Size. unfold buffer_end,result_base in Size.
  destruct (arguments_exact rs (Z.of_nat (List.length (decimal_output z))) R E P S
    ltac:(lia) ltac:(lia)) as ((a&A)&All).
  split.
  - destruct (All a A) as (Ra&Ea&Pa&_).
    eexists. exists a. split; [exact A|].
    apply (decimal_console_loaded _ _ (proj1 (proj1 Ra)) Pa Ea). reflexivity.
  - intros c (t&T&Call). destruct (All t T) as (Rt&Et&Pt&St&Ptr&Len).
    apply (decimal_console_loaded _ _ (proj1 (proj1 Rt)) Pt Et) in Call. subst c.
    unfold payload_ready,sp,decimal_console_state,clear_branch,reset.
    split.
    + split; [preserve_ready;exact Rt|]. simplify_regs. rewrite Et,Ptr,Len,Nat2Z.id.
      split; [reflexivity|]. split; [reflexivity|]. exact (suffix_frame_bytes _ _ _ _ _ Frame).
    + simplify_regs. rewrite St. exact (conj eq_refl S).
Qed.

Definition console_request_path rs last :=
  exists c, start_console rs c /\ call_write c last.

Theorem request_exact z initial rs ram :
  I64 z -> send_ready z initial (rs,ram) ->
  (exists last, console_request_path rs last) /\
  forall last, console_request_path rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup R30 last = Ox"0000000000102A98" /\
    uint (sp last) = uint caller_slot - 32 /\
    requested_bytes ram last = decimal_output z /\
    (forall write, DecimalApplication.full_write write ->
      payload_sent write ram last (decimal_output z)) /\
    (forall write next out n chunk, console_reply write ram last next out n chunk ->
      n < Z.of_nat (List.length (decimal_output z)) -> chunk <> decimal_output z).
Proof.
  intros I Ready. destruct (ready_console z initial rs ram I Ready) as ((c&C)&All).
  assert (L : (0 < List.length (decimal_output z) <= 64)%nat)
    by (pose proof (decimal_output_length z I);lia).
  split.
  - destruct (proj1 (send_payload ram _ c (proj1 (All c C)) L)) as (last&W).
    exists last,c. auto.
  - intros last (t&T&Call). destruct (All t T) as (Payload&Link&Stack).
    destruct (proj2 (send_payload ram _ t Payload L) last Call)
      as ((R&_&_&_&_&_&LR&SP)&Bytes&Enc&Full&Short).
    rewrite LR,SP. exact (conj R (conj Enc (conj Link (conj Stack (conj Bytes (conj Full Short)))))).
Qed.
Print Assumptions request_exact.
