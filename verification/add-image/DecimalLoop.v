Require Import CallerRead.
Require Import Link CheckedAdd FrameBytes DecimalDigits DecimalFrame DecimalInduction.
Require Import SailStdpp.Base armv9_types armv9 SiteWalk DecimalCommit DecimalEmit DecimalTurn.
Import Defs.
Open Scope Z.

Definition loop_state := (regstate * memory)%type.
Definition body_step (s t:loop_state) :=
  exists mid, emit_digit (fst s) (snd s) (snd t) mid /\ turn mid (fst t).
Definition take_loop (s:loop_state) := more (fst s).
Definition loop_at initial sign pc n bs (s:loop_state) :=
  let rs := fst s in
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup _PC rs = pc /\ register_lookup R4 rs = Ox"000000000000000A" /\
  register_lookup R6 rs = sign /\ uint (register_lookup R2 rs) = n /\
  uint (register_lookup SP_EL0 rs) = uint caller_slot - 32 /\
  suffix_frame initial (snd s) buffer_end (uint (register_lookup R5 rs)) bs.

Definition looping initial sign := loop_at initial sign (digit_pc true).
Definition finished_digits initial sign := loop_at initial sign (digit_pc false) 0.

Lemma body_correct initial sign n bs s :
  0 <= n -> (List.length bs < 19)%nat -> looping initial sign n bs s ->
  (exists t, body_step s t) /\
  forall t, body_step s t ->
    let q := n / 10 in
    let next := (48 + n mod 10)::bs in
    if q =? 0 then take_loop t = false /\ finished_digits initial sign next t
    else take_loop t = true /\ looping initial sign q next t.
Proof.
  destruct s as [rs ram]. intros N L (Ready&Enc&PC&Ten&Sign&Value&Stack&Frame).
  cbn [fst snd] in *.
  destruct (emit_digit_exact rs ram initial bs Ready PC Enc Ten ltac:(lia) Frame)
    as ((out&mid&Run)&All).
  split.
  - destruct (All out mid Run) as (R&P&E&_).
    destruct (proj1 (turn_exact mid R E P)) as (last&Next).
    exists (last,out),mid. exact (conj Run Next).
  - intros [last final] (m&Step&Turn). cbn [fst snd] in *.
    destruct (All final m Step) as (R&P&E&T&Stack1&S&Q&F).
    destruct (proj2 (turn_exact m R E P) last Turn) as (R'&E'&P'&V'&T'&C'&Stack2&S').
    rewrite Value in Q,F. rewrite T in T'. rewrite S,Sign in S'.
    assert (V : uint (register_lookup R2 last) = n/10) by (now rewrite V').
    assert (M : more last = negb (n/10 =? 0)) by (unfold more; now rewrite V).
    rewrite Stack1 in Stack2. rewrite <- Stack2 in Stack. rewrite M in P'. rewrite <- C' in F.
    unfold take_loop,finished_digits,looping,loop_at. cbn [fst snd]. rewrite M.
    destruct (n/10 =? 0) eqn:Zero; cbn [negb] in *.
    + apply Z.eqb_eq in Zero. rewrite Zero in V. repeat (split; [assumption || reflexivity|]).
      exact F.
    + repeat (split; [assumption || reflexivity|]). exact F.
Qed.

Theorem loop_complete initial sign n s result :
  0 <= n -> store_digits 19 n [] = Some result ->
  looping initial sign n [] s ->
  terminates loop_state body_step take_loop (finished_digits initial sign result) s.
Proof.
  intros N Digits Start.
  eapply (decimal_induction loop_state body_step take_loop _
    (looping initial sign) (finished_digits initial sign) (body_correct initial sign)
    19 n [] s result); [cbn;lia|exact N|exact Digits|exact Start|auto].
Qed.
Print Assumptions loop_complete.
