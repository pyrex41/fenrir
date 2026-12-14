(* A concrete post-option wrapper state. Boot reachability remains separate. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes SailBoundaries
  WrapperSeed QuietMemory InputRead EntryBuffer EntryMemory DecimalImage DecimalLoaded
  DecimalStrings DecimalMemory DecimalLinkStrings DecimalStartup.
Require DecimalProcess DecimalApplication DecimalRequest.
Open Scope Z_scope.

Definition prepared_ram x y := set_level (decimal_wrapper_ram x y) 0.

Definition decimal_layout x y := DecimalApplication.Launch
  0x108000 0x131000 0x140000 0x1000f0 (DecimalRequest.request x y).

Lemma decimal_layout_valid x y : DecimalApplication.valid (decimal_layout x y) x y.
Proof.
  unfold DecimalApplication.valid,decimal_layout.
  cbn [DecimalApplication.info DecimalApplication.resume DecimalApplication.stack
       DecimalApplication.cmd DecimalApplication.input].
  unfold modulus. repeat split; try reflexivity; try lia.
Qed.

Definition decimal_prepared x y m rs :=
  decimal_startup_contract m rs /\ request_buffer x y m /\ decimal_strings m /\
  log_level m = 0 /\ DecimalProcess.parse_quiet (DecimalProcess.arguments x y) =
    Some (log_level m, DiagnosticBytes.bytes m (DecimalApplication.cmd (decimal_layout x y)) 129).

Theorem prepared_pair x y : I64 x -> I64 y ->
  decimal_prepared x y (prepared_ram x y) wrapper_registers.
Proof.
  intros X Y. unfold prepared_ram.
  pose proof (decimal_wrapper_request x y X Y) as Request.
  assert (Bytes:request_buffer x y (set_level (decimal_wrapper_ram x y) 0)).
  { unfold request_buffer. rewrite level_bytes;[exact Request|].
    change (0x107068 + 4 <= 0x131000). lia. }
  split.
  - destruct wrapper_initialized as (R&E&S&P&B).
    split;[exact R|]. split;[exact E|]. split;[exact S|]. split;[exact P|].
    split;[exact B|]. unfold points_to_input,set_level.
    rewrite load_frame;[exact (decimal_wrapper_info x y)|].
    right. change (0x107068 + 4 <= 0x108000). lia.
  - split;[exact Bytes|]. split.
    + destruct (decimal_wrapper_strings x y) as (A&B).
      split; intros q Q; unfold set_level;
        [rewrite unchanged;[apply A;exact Q|]|rewrite unchanged;[apply B;exact Q|]].
      all: left; unfold log_cell; unfold DecimalImage.message,DecimalLoaded.app,
        DecimalImage.site_bytes in Q; cbn [List.length] in Q; lia.
    + rewrite level_readback. split;[reflexivity|].
      change (DiagnosticBytes.bytes (set_level (decimal_wrapper_ram x y) 0)
        (DecimalApplication.cmd (decimal_layout x y)) 129 = DecimalRequest.request x y) in Bytes.
      rewrite Bytes. apply DecimalProcess.parse_request.
Qed.
Print Assumptions prepared_pair.
