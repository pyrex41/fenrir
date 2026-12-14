(* Any partial parser run in the prepared wrapper has a continuation.
   Preserve the particular prefix, including all prior replies. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link CheckedAdd FrameBytes Segment SegmentBind WrapperSeed EntryMemory EntryBuffer
  DecimalPrepared DecimalClassified DecimalAnsweredStartup DecimalAnsweredCall
  DecimalAnsweredParser DecimalCallEntry DecimalCallRun DecimalTerminal DecimalExecution.
Require DecimalApplication.
Import Defs.
Open Scope Z.

Lemma after_prefix S prefix suffix (post:S -> Prop) s t :
  progresses S (List.app prefix suffix) post s ->
  follows_segment S prefix s t -> progresses S suffix post t.
Proof.
  intros H P. apply (proj2 (segment_compose _ _ _ _ _)) in H.
  exact (proj2 (segment_result _ _ _ _ H) t P).
Qed.

Definition completes_from write ram start :=
  (exists next dispatched, call_run start ram next dispatched) /\
  forall next dispatched, call_run start ram next dispatched ->
    exists last out bytes, terminal_run write next dispatched last out bytes.

Definition prefix_progress write initial ram :=
  (exists q input, startup_run initial ram q input) /\
  forall q input, startup_run initial ram q input ->
    forall prefix suffix t, answered_parse_checked input = List.app prefix suffix ->
      follows_segment regstate prefix q t ->
      progresses regstate suffix (completes_from write input) t.

Theorem parser_progress x y ram write {initial : regstate} :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram initial ->
  prefix_progress write initial ram.
Proof.
  intros X Y W Ready. destruct (answer_to_call x y ram write X Y W Ready) as (Run&All).
  split;[exact Run|]. intros q input U prefix suffix t E P.
  destruct (All q input U) as (Eq&Paths).
  destruct (proj2 (prepared_runs _ _ _ _ X Y W Ready) q input U) as (_&Cmd&_).
  subst input.
  destruct Ready as (_&Req&_).
  pose proof (proj1 (preserved_request x y ram X Y Req)) as Buffer.
  pose proof (answered_checked_request x y _ q X Y Cmd Buffer) as Calls.
  rewrite E in Paths,Calls.
  pose proof (after_prefix _ _ _ _ _ _ Calls P) as C.
  pose proof (after_prefix _ _ _ _ _ _ Paths P) as K.
  clear E P Paths Calls. revert t C K. induction suffix as [|step more IH]; intros t C K.
  - cbn [progresses] in C,K. destruct C as (R&Enc&S&A&B&PC&_).
    assert (Call:pair_call_ready x y t)
      by exact (conj R (conj Enc (conj S (conj A (conj B PC))))).
    destruct (call_result _ _ _ _ _ _ _ Call K) as (Start&Each).
    split;[exact Start|]. intros next dispatched D.
    exact (proj1 (terminal_result _ _ _ _ _ _ _ (proj2 (Each next dispatched D)))).
  - split;[exact (proj1 C)|]. intros z Z.
    exact (IH z (proj2 C z Z) (proj2 K z Z)).
Qed.
(* Assumptions reported together in DecimalMatchedPaths. *)
