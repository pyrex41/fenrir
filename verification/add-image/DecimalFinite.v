(* A stream of continuing digit iterations cannot follow any actual
   dispatch from a prepared wrapper. No digit count is supplied. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link CheckedAdd FrameBytes Segment WrapperSeed EntryMemory EntryBuffer
  DecimalPrepared DecimalClassified DecimalAnsweredStartup DecimalAnsweredCall
  DecimalAnsweredParser DecimalCallEntry DecimalCallRun DecimalTerminal
  DecimalInduction DecimalLoop DecimalEntry DecimalOutcome DecimalSuccess.
Require DecimalApplication.
Import Defs.
Open Scope Z.

Lemma no_continuing_stream S step again post s :
  terminates S step again post s ->
  forall stream : nat -> S, stream O = s ->
  (forall i, step (stream i) (stream (Datatypes.S i)) /\
             again (stream (Datatypes.S i)) = true) -> False.
Proof.
  intro T. revert s T. fix IH 2. intros s T stream Eq Next.
  destruct T as [s _ All].
  destruct (Next O) as (B&A).
  rewrite Eq in B. destruct (All _ B) as [Continue _].
  exact (IH _ (Continue A) (fun i => stream (Datatypes.S i))
    eq_refl (fun i => Next (Datatypes.S i))).
Qed.

Definition finite_digits initial ram :=
  forall q input start next dispatched first,
    startup_run initial ram q input ->
    follows_segment regstate (answered_parse_checked input) q start ->
    call_run start input next dispatched ->
    enter_digits next first ->
    forall stream : nat -> loop_state, stream O = (first,dispatched) ->
    (forall i, body_step (stream i) (stream (Datatypes.S i)) /\
               take_loop (stream (Datatypes.S i)) = true) -> False.

Theorem wrapper_finite_digits x y ram write {initial : regstate} :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram initial -> finite_digits initial ram.
Proof.
  intros X Y W Ready q input start next dispatched first U P C F.
  destruct (proj2 (answer_to_call x y ram write X Y W Ready) q input U)
    as (Eq&Parse).
  destruct (proj2 (prepared_runs _ _ _ _ X Y W Ready) q input U) as (_&Cmd&_).
  subst input. destruct Ready as (_&Req&_).
  pose proof (proj1 (preserved_request x y ram X Y Req)) as Buffer.
  destruct (proj2 (segment_result _ _ _ _
    (answered_checked_request x y _ q X Y Cmd Buffer)) start P) as (R&E&S&A&B&PC&_).
  assert (Call:pair_call_ready x y start)
    by exact (conj R (conj E (conj S (conj A (conj B PC))))).
  pose proof (proj2 (segment_result _ _ _ _ Parse) start P) as K.
  destruct (proj2 (call_result _ _ _ _ _ _ _ Call K) next dispatched C)
    as (_&[(_&_&_&_&Loop)|(_&_&_&_&Overflow)]).
  - exact (no_continuing_stream _ _ _ _ _ (Loop first F)).
  - destruct (proj1 Overflow) as (h&mem&chunk&H).
    exfalso. eapply exclusive_entry;[exact F|exact H].
Qed.
Print Assumptions wrapper_finite_digits.
