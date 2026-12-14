(* The heap initializer writes the words after si.cmdline and saves
   registers on the stack. The wrapper needs only five byte ranges to
   survive from the earlier publication of the command pointer. *)
Require Import Link CheckedAdd FrameBytes CallerBytes DiagnosticBytes InputRead
  EntryBuffer QuietMemory DecimalImage DecimalLoaded DecimalStrings DecimalPrepared
  DecimalStartup DecimalBootJoin DecimalBootMove DecimalOptionRam DecimalQuietSetter.
Require DecimalOptionRun DecimalQuietCopy DecimalProcess.
Open Scope Z_scope.

Definition covers (p:Z) (n:nat) q := p <= q < p + Z.of_nat n.
Definition wrapper_reads q :=
  covers 0x108000 8 q \/ covers 0x131000 129 q \/ covers log_cell 4 q \/
  covers (app+228) 15 q \/ covers message (List.length site_bytes) q.
Definition runtime_frame (before after:memory) :=
  forall q, wrapper_reads q -> after q = before q.

Lemma frame_bytes n (before after:memory) p :
  (forall q, covers p n q -> after q = before q) ->
  bytes after p n = bytes before p n.
Proof.
  unfold covers. revert p. induction n; intros p H;[reflexivity|].
  rewrite Nat2Z.inj_succ in H. cbn [bytes]. rewrite H by lia.
  f_equal. apply IHn. intros q Q. apply H. lia.
Qed.

Lemma prepared_frame x y m out rs :
  decimal_prepared x y m rs -> runtime_frame m out -> decimal_prepared x y out rs.
Proof.
  intros ((R&E&S&P&B&Ptr)&Req&(A&D)&Log&Args) F.
  assert (Cmd:bytes out 0x131000 129 = bytes m 0x131000 129).
  { apply frame_bytes. intros q Q. apply F. right. left. exact Q. }
  assert (Level:log_level out = log_level m).
  { apply load_preserved_range. intros q Q. apply F. right. right. left. exact Q. }
  split.
  - refine (conj R (conj E (conj S (conj P (conj B _))))).
    unfold points_to_input in *. rewrite <- Ptr. apply load_preserved_range.
    intros q Q. apply F. left. exact Q.
  - split.
    + unfold request_buffer in *. rewrite <- Req. exact Cmd.
    + split.
      * split;intros q Q;rewrite F.
        -- exact (A q Q).
        -- right. right. right. left. exact Q.
        -- exact (D q Q).
        -- right. right. right. right. exact Q.
      * rewrite Level. split;[exact Log|].
        change (DecimalProcess.parse_quiet (DecimalProcess.arguments x y) =
          Some (log_level m,bytes out 0x131000 129)).
        now rewrite Cmd.
Qed.

Lemma frame_store m p n value :
  (forall q, wrapper_reads q -> q < p \/ p + Z.of_nat n <= q) ->
  runtime_frame m (store n m p value).
Proof. intros F q Q. apply unchanged. exact (F q Q). Qed.

Lemma heap_and_stack_frame m p n value :
  (0x108008 <= p /\ p + Z.of_nat n <= 0x131000 \/ 0x131081 <= p) ->
  runtime_frame m (store n m p value).
Proof.
  intro Bounds. apply frame_store. intros q Q.
  unfold wrapper_reads,covers,log_cell,app,message,site_bytes in Q.
  cbn [List.length] in Q. lia.
Qed.

Lemma runtime_frame_trans m n k :
  runtime_frame m n -> runtime_frame n k -> runtime_frame m k.
Proof. intros A B q Q. exact (eq_trans (B q Q) (A q Q)). Qed.

(* The three non-stack stores on the successful mem_lock_heap path.
   Values are arbitrary because none of the fields overlap si.cmdline. *)
Definition heap_fields m start size :=
  store 8 (store 4 (store 8 m 0x108008 start) 0x108018 1) 0x108010 size.

Lemma heap_fields_frame m start size :
  runtime_frame m (heap_fields m start size).
Proof.
  unfold heap_fields.
  eapply runtime_frame_trans;[|apply heap_and_stack_frame;left;split;lia].
  eapply runtime_frame_trans;[|apply heap_and_stack_frame;left;split;lia].
  apply heap_and_stack_frame. left. split;lia.
Qed.

Theorem heap_to_live_wrapper x y a b reply handler rs out :
  I64 x -> I64 y ->
  DecimalOptionRun.match_and_set a b reply
    (DecimalQuietCopy.copy_quiet (DecimalQuietCopy.option_ram x y)) = Some handler ->
  runtime_frame (publish_input (contents handler)) out -> heap_return rs ->
  (exists last, decimal_boot_move_instr rs last) /\
  forall last, decimal_boot_move_instr rs last -> decimal_prepared x y out last.
Proof.
  intros X Y H F Ready.
  destruct (heap_to_wrapper x y a b reply handler rs X Y H Ready) as (Run&Each).
  split;[exact Run|]. intros last Step.
  exact (prepared_frame _ _ _ _ _ (Each last Step) F).
Qed.
Print Assumptions heap_and_stack_frame.
Print Assumptions heap_to_live_wrapper.
