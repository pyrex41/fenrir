(* Both the 128 argument bits and the final terminator use LDRB.
   A read must preserve the entire request memory for the next step. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmDecode.
Require Import Link SiteWalk FrameBytes SailOpening SailRetry SailStage SailReporter SailStackRequests
  SailWordStep ScanReply DigitDecode DigitRead DigitWindow DigitStage DigitFinish
  EntryBuffer DecimalWords DecimalDigitResult DecimalEndWords DecimalEndLoad DecimalMust DecimalRuns.
Import Defs.
Open Scope Z.

Lemma must_octet A ram p a d v Q rs (m:Mon A) post :
  byte_step ram p a d v Q rs m ->
  (forall r op, Q r op -> must op r ram post) ->
  must m rs ram post.
Proof.
  intros Step Next. destruct Step as [r k R P V K T Tag Bytes All].
  cbn [must response]. rewrite P.
  assert (One:forall addr, load (N.to_nat 1%N) ram addr = ram addr).
  { intro addr. change (ram addr + 256 * 0 = ram addr). lia. }
  rewrite One.
  split.
  - exists v. exact (eq_trans Bytes (octet_unsigned v)).
  - intros w b W. apply Next. apply All.
    exact (eq_trans W (eq_sym (octet_unsigned w))).
Qed.

Theorem digit_must x y rs ram pc i :
  ready_at rs -> register_lookup R2 rs = request_at i ->
  (i <= 128)%nat -> request_buffer x y ram ->
  must (__DecodeA64 pc (decimal_word 7)) (reset rs) ram
    (fun last out _ => last = digit_final (mark_pair 633 rs) (request_octet x y i)
                        /\ out = ram).
Proof.
  intros R B L In. pose proof (decode_digit x y rs ram pc i R B L In) as Dec.
  eapply must_stage;[exact Dec|].
  intros s m (->&Ready&d&G&->&Read).
  eapply must_stage;[exact (finish_digit _ _ _ _ _ Ready Read)|].
  intros t z (_&a&_&Step).
  eapply must_octet;[exact Step|]. intros u op End.
  eapply must_stage;[exact End|]. intros q tail (->&->).
  split;reflexivity.
Qed.

Theorem argument_read x y rs ram pc i :
  ready_at rs -> register_lookup R2 rs = request_at i ->
  (i <= 128)%nat -> request_buffer x y ram ->
  let op := __DecodeA64 pc (decimal_word (if Nat.eqb i 128 then 17%nat else 7%nat)) in
  (exists t out v, ram_run (reset rs) ram op t out v) /\
  forall t out v, ram_run (reset rs) ram op t out v ->
    t = digit_final (mark_pair 633 rs) (request_octet x y i) /\ out = ram.
Proof.
  intros R B L In op. unfold op.
  assert (E : decimal_word (if Nat.eqb i 128 then 17%nat else 7%nat) = decimal_word 7).
  { destruct (Nat.eqb i 128);[apply end_load_same|reflexivity]. }
  rewrite E. pose proof (digit_must x y rs ram pc i R B L In) as D.
  split;[eapply must_inhabited;exact D|]. intros t out v Run.
  exact (must_all _ _ _ _ _ _ _ _ Run D).
Qed.
Print Assumptions argument_read.
