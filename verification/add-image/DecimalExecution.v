(* One execution relation. The input is memory and the starting registers,
   with no predicted operands, arithmetic branch, bytes, status or final RAM. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link CheckedAdd FrameBytes Segment WrapperSeed EntryMemory EntryBuffer
  QuietMemory DecimalPrepared DecimalClassified DecimalAnsweredStartup DecimalAnsweredCall
  DecimalAnsweredParser DecimalCallEntry DecimalCallRun DecimalTerminal
  DecimalExitProjection DecimalQuietScratch DecimalFinalFrame.
Require DecimalImage DecimalApplication.
Import Defs.
Open Scope Z.

Definition wrapper_run write rs ram last out bytes :=
  exists q input start next dispatched,
    startup_run rs ram q input /\
    follows_segment regstate (answered_parse_checked input) q start /\
    call_run start input next dispatched /\
    terminal_run write next dispatched last out bytes.

Definition wrapper_result write rs ram status chunks level cell :=
  (exists last out bytes, wrapper_run write rs ram last out bytes) /\
  forall last out bytes, wrapper_run write rs ram last out bytes ->
    bytes = List.concat chunks /\ uint (register_lookup R0 last) = status /\
    observe_exit (exit_projection last) = Some (0x1029c4,94,status,-48,true) /\
    load 8 out DecimalImage.slot = cell /\ log_level out = level.

Theorem execution_result x y ram write {initial : regstate} :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram initial ->
  wrapper_result write initial ram (pair_status x y) (pair_chunks x y)
    (log_level (dispatch_memory x y ram)) (load 8 (dispatch_memory x y ram) DecimalImage.slot).
Proof.
  intros X Y W Ready.
  destruct (answer_to_call x y ram write X Y W Ready) as ((q&input&Q)&All).
  destruct (prepared_runs _ _ _ _ X Y W Ready) as (_&Commands).
  destruct Ready as (_&Req&_).
  pose proof (proj1 (preserved_request x y ram X Y Req)) as Buffer.
  assert (Call:forall u mem start, startup_run initial ram u mem ->
      follows_segment regstate (answered_parse_checked mem) u start ->
      pair_call_ready x y start).
  { intros u mem start Step Path. destruct (Commands u mem Step) as (->&Cmd&_).
    destruct (proj2 (segment_result _ _ _ _ (answered_checked_request x y _ u X Y Cmd Buffer))
      start Path) as (R&E&S&A&B&P&_).
    exact (conj R (conj E (conj S (conj A (conj B P))))). }
  split.
  - destruct (All q input Q) as (Eq&Parse).
    destruct (segment_result _ _ _ _ Parse) as ((start&P)&K).
    destruct (call_result _ _ _ _ _ _ _ (Call q input start Q P) (K start P))
      as ((next&dispatched&C)&After).
    destruct (proj1 (terminal_result _ _ _ _ _ _ _ (proj2 (After next dispatched C))))
      as (last&out&bytes&T).
    exists last,out,bytes,q,input,start,next,dispatched.
    split;[exact Q|]. split;[exact P|]. rewrite Eq. exact (conj C T).
  - intros last out bytes (u&mem&start&next&dispatched&U&P&C&T).
    destruct (All u mem U) as (Eq&Parse).
    pose proof (proj2 (segment_result _ _ _ _ Parse) start P) as K.
    rewrite Eq in C.
    destruct (proj2 (call_result _ _ _ _ _ _ _ (Call u mem start U P) K)
      next dispatched C) as (Same&End).
    rewrite <- Same. exact (proj2 (terminal_result _ _ _ _ _ _ _ End) last out bytes T).
Qed.
(* Assumptions reported together in DecimalMatchedPaths. *)
