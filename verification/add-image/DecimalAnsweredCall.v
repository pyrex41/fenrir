(* The parser uses exactly the memory produced by the first two words.
   Its postcondition hands the actual operands to the arithmetic proof. *)
Require Import Link CheckedAdd AddFlag armv9_types Segment SegmentBind WrapperSeed
  EntryMemory EntryBuffer DecimalPrepared DecimalStrings DecimalLinkStrings
  DecimalInputAdvance DecimalEndPath DecimalCallEntry DecimalBodyInvoke DecimalRestore
  DecimalDispatch DecimalOutcome DecimalToReporter DecimalDigits DecimalReporterEnd
  DecimalClassified DecimalRamPaths DecimalPaths DecimalAnsweredStartup
  DecimalAnsweredParser.
Require DecimalApplication DecimalLoaded.
Open Scope Z_scope.

Definition parsed_runs x y ram write initial :=
  (exists q out, startup_run initial ram q out) /\
  forall q out, startup_run initial ram q out ->
    out = link_ram ram /\
    progresses regstate (answered_parse_checked out)
      (ram_call write x y ram (pair_status x y) (pair_chunks x y)) q.

Theorem answer_to_call x y ram write {initial : regstate} :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram initial -> parsed_runs x y ram write initial.
Proof.
  intros X Y W Ready.
  destruct (prepared_runs x y ram write X Y W Ready) as (Run&All).
  destruct Ready as (_&Req&Str&_).
  split;[exact Run|]. intros q out Q.
  destruct (All q out Q) as (->&Cmd&_). split;[reflexivity|].
  pose proof (proj1 (preserved_request x y ram X Y Req)) as Buffer.
  eapply segment_map;[exact (answered_checked_request x y _ q X Y Cmd Buffer)|].
  intros t (R&E&S&A&B&P&_).
  assert (Call:pair_call_ready x y t)
    by exact (conj R (conj E (conj S (conj A (conj B P))))).
  apply ram_call_lift;[exact X|exact Y|].
  unfold pair_status,pair_chunks. destruct (overflow_bit x y) eqn:F.
  - pose proof (proj1 (proj1 (flag_correct x y X Y)) F) as Bad.
    right. split;[exact Bad|]. split;[reflexivity|]. split;[reflexivity|].
    eapply segment_map;[exact (overflow_from_call x y t X Y Bad Call)|].
    intros u U. split;[exact U|].
    exact (reporter_to_dispatch write x y _ u X Y Bad W
      (decimal_link_strings ram Str) (proj1 (saved_link_bytes ram)) U).
  - pose proof (pair_in_range x y X Y F) as Good.
    left. split;[exact Good|]. split;[reflexivity|]. split;[reflexivity|].
    exact (success_from_call write x y t _ X Y Good W Call (proj1 (saved_link_bytes ram))).
Qed.
(* Assumptions reported together in DecimalMatchedPaths. *)
