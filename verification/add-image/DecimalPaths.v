(* Tie the observable pair to both continuations of the same parsed call. *)
Require Import Link CheckedAdd AddFlag armv9_types Segment SegmentBind WrapperSeed
  QuietMemory EntryMemory DecimalStartup DecimalPrepared DecimalStrings DecimalLinkStrings
  DecimalParsed DecimalEndPath DecimalCallEntry DecimalBodyInvoke DecimalRestore
  DecimalDispatch DecimalOutcome DecimalToReporter DecimalDigits DecimalReporterEnd.
Require DecimalApplication DecimalLoaded.
Open Scope Z_scope.

Definition observed_call write x y ram status chunks rs :=
  (I64 (x+y) /\ status = 0 /\ chunks = cons (decimal_output (x+y)) nil /\
    progresses regstate (List.app call_steps (cons normal_path (cons dispatch nil)))
      (returned_outcome write x y ram status chunks) rs) \/
  (~ I64 (x+y) /\ status = 1 /\
    chunks = cons DecimalLoaded.prefix (cons DecimalApplication.site nil) /\
    progresses regstate (List.app call_steps (cons overflow_prefix nil))
      (fun t => report_start t /\ reporter_end x y ram t (fun last out =>
        returned_pair x y last out /\ progresses regstate (cons dispatch nil)
          (returned_outcome write x y out status chunks) last)) rs).

Definition observed_wrapper write x y ram status chunks rs :=
  log_level (link_ram ram) = 0 /\
  startup_path x y ram
    (progresses regstate (parse_checked (link_ram ram))
      (observed_call write x y (link_ram ram) status chunks)) rs.

Theorem wrapper_observation write x y ram status chunks rs :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram rs ->
  ((~ I64 (x+y) /\ status = 1 /\ chunks = cons DecimalLoaded.prefix
      (cons DecimalApplication.site nil)) \/
   (I64 (x+y) /\ status = 0 /\ chunks = cons (decimal_output (x+y)) nil)) ->
  observed_wrapper write x y ram status chunks rs.
Proof.
  intros X Y W (Start&Req&Str&Level&_) Verdict.
  split;[now rewrite saved_level|].
  apply decimal_startup_lift;[exact Start|]. intros q Q.
  eapply segment_map;[exact (parsed_arithmetic write x y ram q X Y W Req Q)|].
  intros t (Good&Bad). destruct Verdict as [(Out&->&->)|(In&->&->)].
  - right. split;[exact Out|]. split;[reflexivity|]. split;[reflexivity|].
    eapply segment_map;[exact (Bad Out)|]. intros u U. split;[exact U|].
    exact (reporter_to_dispatch write x y _ u X Y Out W
      (decimal_link_strings ram Str) (proj1 (saved_link_bytes ram)) U).
  - left. exact (conj In (conj eq_refl (conj eq_refl (Good In)))).
Qed.
Print Assumptions wrapper_observation.
