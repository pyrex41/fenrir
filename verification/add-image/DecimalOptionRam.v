(* Command option handling leaves both the original command and a stack
   copy in memory. The pointer stored by the runtime skips the option. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes ArgumentBytes
  CompareOption DecimalStrings DecimalMemory DecimalQuietCopy DecimalOptionMatch
  DecimalImage DecimalLoaded DecimalPrepared EntryBuffer InputRead QuietMemory WrapperSeed.
Require DecimalApplication DecimalRequest DecimalProcess.
Open Scope Z_scope.

Definition publish_input m := store 8 m 0x108000 (arg_base+14).
Definition matched_ram x y := publish_input (set_level (copy_quiet (option_ram x y)) 0).

Lemma matched_low x y q : q < log_cell ->
  matched_ram x y q = decimal_image_ram q.
Proof.
  intro Q. unfold log_cell in Q.
  unfold matched_ram,publish_input,set_level.
  rewrite unchanged by (left;lia). rewrite unchanged by (left;exact Q).
  rewrite quiet_copy_frame by (left;unfold quiet_copy_address;lia).
  unfold option_ram. rewrite option_frame by (left;unfold arg_base;lia).
  unfold decimal_command_region.
  rewrite (proj2 (Z.leb_gt 0x131000 q) ltac:(lia)). reflexivity.
Qed.

Lemma matched_request x y : I64 x -> I64 y ->
  request_buffer x y (matched_ram x y).
Proof.
  intros X Y. pose proof (decimal_wrapper_request x y X Y) as R.
  change (bytes (decimal_wrapper_ram x y) 0x131000 129 = Request.request x y) in R.
  change (bytes (matched_ram x y) 0x131000 129 = Request.request x y).
  rewrite <- R.
  assert (K:forall n p, 0x131000 <= p -> p + Z.of_nat n <= quiet_copy_address ->
    bytes (matched_ram x y) p n = bytes (decimal_wrapper_ram x y) p n).
  { induction n;intros p L H;[reflexivity|].
    rewrite Nat2Z.inj_succ in H. cbn [bytes]. rewrite IHn by lia.
    f_equal. unfold matched_ram,publish_input,set_level,decimal_wrapper_ram.
    rewrite unchanged by (right;change (0x108000 + 8 <= p);lia).
    rewrite unchanged by (right;change (0x107068 + 4 <= p);lia).
    rewrite quiet_copy_frame by lia. unfold option_ram.
    rewrite option_frame by lia. symmetry. apply unchanged.
    right. change (0x108000+8 <= p). lia. }
  apply K;[lia|]. unfold quiet_copy_address. change (Z.of_nat 129) with 129. lia.
Qed.

Theorem matched_prepared x y : I64 x -> I64 y ->
  decimal_prepared x y (matched_ram x y) wrapper_registers.
Proof.
  intros X Y. pose proof (matched_request x y X Y) as Bytes.
  split.
  - destruct wrapper_initialized as (R&E&S&P&B).
    split;[exact R|]. split;[exact E|]. split;[exact S|]. split;[exact P|].
    split;[exact B|]. unfold points_to_input,matched_ram,publish_input.
    change (load 8 (store 8 (set_level (copy_quiet (option_ram x y)) 0) 0x108000 0x131000) 0x108000 = 0x131000).
    apply readback. change (0 <= 0x131000 < 18446744073709551616). lia.
  - split;[exact Bytes|]. split.
    + split;intros q Q;apply matched_low;unfold log_cell.
      * unfold app in Q. lia.
      * change (message <= q < message + 47) in Q. unfold message in Q. lia.
    + assert (L:log_level (matched_ram x y) = 0).
      { unfold matched_ram,publish_input,log_level. rewrite load_frame.
        - exact (level_readback (copy_quiet (option_ram x y))).
        - left. change (0x107068 + 4 <= 0x108000). lia. }
      rewrite L. split;[reflexivity|].
      change (bytes (matched_ram x y) (DecimalApplication.cmd (decimal_layout x y)) 129 =
        DecimalRequest.request x y) in Bytes.
      rewrite Bytes. apply DecimalProcess.parse_request.
Qed.
Print Assumptions matched_prepared.
