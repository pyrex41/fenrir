(* Keep the location cell and log level visible through formatting. *)
Require Import Link FrameBytes CallerBytes QuietMemory SailBoundaries
  DecimalFormatted DecimalHelperReturn DecimalClassified EntryMemory.
Require DecimalImage.
Open Scope Z_scope.

Lemma decimal_send_ready_preserves z initial rs ram :
  send_ready z initial (rs,ram) ->
  load 8 ram DecimalImage.slot = load 8 initial DecimalImage.slot /\
  log_level ram = log_level initial.
Proof.
  intros (_&_&_&_&_&Outside). split.
  - apply load_preserved_range. intros q Q.
    change (0x108058 <= q < 0x108058+8) in Q.
    apply Outside. left. change (q < 0x13ffd0). lia.
  - unfold log_level. apply load_preserved_range. intros q Q.
    change (0x107068 <= q < 0x107068+4) in Q.
    apply Outside. left. change (q < 0x13ffd0). lia.
Qed.

Lemma decimal_reporter_log_preserved x y m :
  log_level (DecimalHelperReturn.reporter_bytes (sample_layout x y) m) = log_level m.
Proof.
  destruct (DecimalHelperReturn.report_frame _ _ _ m (proj1 (two_views x y)))
    as (_&_&_&_&_&_&Outside&_).
  unfold log_level. apply load_preserved_range. intros q Q.
  change (0x107068 <= q < 0x107068+4) in Q. apply Outside.
  - left. change (q < 0x13ffe0). lia.
  - left. change (q < 0x108058). lia.
Qed.

Lemma dispatch_level x y m :
  log_level (dispatch_memory x y m) = log_level m.
Proof.
  unfold dispatch_memory. destruct (AddFlag.overflow_bit x y).
  - rewrite decimal_reporter_log_preserved. apply saved_level.
  - apply saved_level.
Qed.
Print Assumptions decimal_send_ready_preserves.
Print Assumptions dispatch_level.
