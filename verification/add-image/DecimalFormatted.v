Require Import Link CheckedAdd AddFlag FrameBytes DecimalDigits DecimalFrame DecimalInduction.
Require Import SailStdpp.Base armv9_types armv9 SiteWalk DecimalCommit DecimalTurn DecimalLoop.
Require Import DecimalSelect DecimalMagnitudeLoop CallerRead.
Import Defs.
Open Scope Z_scope.

Lemma continue_loop (S : Type) (step:S -> S -> Prop) again (P Q:S -> Prop) :
  (forall s, P s -> Q s) ->
  forall s, terminates S step again P s -> terminates S step again Q s.
Proof.
  intros K. fix IH 2. intros s H. destruct H as [s Progress Next].
  apply iteration; [exact Progress|]. intros t Run. destruct (Next t Run) as (More&End). split.
  - intro Yes. exact (IH t (More Yes)).
  - intro No. apply K. exact (End No).
Qed.

Definition send_ready z initial (s:loop_state) :=
  let rs := fst s in
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup _PC rs = Ox"0000000000102A88" /\
  uint (register_lookup SP_EL0 rs) = uint caller_slot - 32 /\
  suffix_frame initial (snd s) buffer_end (uint (register_lookup R5 rs)) (decimal_output z) /\
  (forall a, a < uint caller_slot - 32 \/ uint caller_slot <= a ->
    snd s a = initial a).

Definition finish_sign z initial (s:loop_state) :=
  (exists out last, choose_sign (fst s) (snd s) out last) /\
  forall out last, choose_sign (fst s) (snd s) out last -> send_ready z initial (last,out).

Theorem formatted z ram rs :
  I64 z ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = digit_pc true ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  uint (register_lookup R5 rs) = uint caller_slot ->
  uint (register_lookup SP_EL0 rs) = uint caller_slot - 32 ->
  uint (register_lookup R2 rs) = signed_magnitude z ->
  uint (register_lookup R6 rs) = z mod 18446744073709551616 ->
  terminates loop_state body_step take_loop (finish_sign z ram) (rs,ram).
Proof.
  intros I R E P T C Stack V Sign.
  destruct (magnitude_loop z ram rs I R E P T C Stack V) as (bs&Bytes&Length&Loop).
  eapply continue_loop; [|exact Loop].
  intros [mid mem] (Rm&Em&Pm&_&Sm&_&Sp&Frame). cbn [fst snd] in *.
  unfold finish_sign. cbn [fst snd].
  rewrite <- Sm in Sign.
  destruct (sign_exact mid mem ram bs z I Sign Rm Em Pm Length Frame) as (Progress&All).
  split; [exact Progress|]. intros out last Run.
  destruct (All out last Run) as (Rl&El&Pl&SpLast&F). rewrite Bytes in F.
  rewrite <- SpLast in Sp.
  exact (conj Rl (conj El (conj Pl (conj Sp (conj F
    (proj2 (allocated_suffix _ _ _ _ F (proj2 (signed_digits_exact z I))))))))).
Qed.
Print Assumptions formatted.

Require Import DecimalEntry.

Theorem formatter_from_success rs ram z :
  I64 z -> uint (register_lookup R0 rs) = z mod 18446744073709551616 ->
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A4C" ->
  register_lookup SP_EL0 rs = caller_slot ->
  (exists first, enter_digits rs first) /\
  forall first, enter_digits rs first ->
    terminates loop_state body_step take_loop (finish_sign z ram) (first,ram).
Proof.
  intros I U R E P S.
  destruct (enter_digits_exact rs z I U R E P S) as (Progress&All).
  split; [exact Progress|]. intros first Run.
  destruct (All first Run) as (Ready&Enc&PC&Ten&Cursor&Stack&Sign&Value).
  apply formatted; [exact I|exact Ready|exact Enc|exact PC|exact Ten|
    now rewrite Cursor|exact Stack|exact Value|exact Sign].
Qed.
Print Assumptions formatter_from_success.
