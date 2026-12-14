Require Import Link CheckedAdd AddFlag Call Request FrameBytes OutputDigit OutputFrame.
Require Import Segment SegmentBind Countdown.
Open Scope Z_scope.

(* Byte-level specification, with no claim yet about the Sail store. *)
Definition writer := (Z * memory)%type.
Definition emit_bit base (remaining:nat) (s t:writer) :=
  t = (Z.shiftr (fst s) 1,
       replace_byte (snd s) (base+Z.of_nat remaining) (48+Z.land (fst s) 1)).
Definition emitting initial base width u remaining (s:writer) :=
  let done := (width-remaining)%nat in
  fst s = u / 2^Z.of_nat done /\ written_suffix initial (snd s) base width u done.

Theorem emit_progress initial base width u :
  progresses writer (countdown writer (fun n => [emit_bit base n]) width)
    (emitting initial base width u 0) (u,initial).
Proof.
  eapply countdown_progress.
  - unfold emitting. rewrite Nat.sub_diag. split;[cbn;now rewrite Z.div_1_r|apply suffix_empty].
  - intros n [q ram] L (Q&H). cbn [fst snd] in Q,H.
    eapply segment_step;[intro t;unfold emit_bit;cbn [fst snd];reflexivity|].
    cbn [progresses]. unfold emitting. cbn [fst snd]. rewrite Q.
    replace (width-n)%nat with (S (width-S n)) by lia.
    split;[exact (proj2 (output_extraction u (width-S n)%nat))|].
    pose proof (suffix_store initial ram base width u (width-S n)%nat ltac:(lia) H) as Step.
    replace (width-S (width-S n))%nat with n in Step by lia. exact Step.
Qed.
Print Assumptions emit_progress.

Theorem format_sum initial base z :
  progresses writer (countdown writer (fun n => [emit_bit base n]) 64)
    (fun s => (forall i, (i < 64)%nat -> snd s (base+Z.of_nat i) = List.nth i (bits z) 0) /\
      (forall p, p < base \/ base+64 <= p -> snd s p = initial p))
    (z mod modulus,initial).
Proof.
  eapply segment_map;[exact (emit_progress initial base 64 (z mod modulus))|].
  intros s (_&H). exact (suffix_complete initial (snd s) base z H).
Qed.
Print Assumptions format_sum.

Lemma wrong_direction :
  let blank := fun _ : Z => 0 in
  ~ written_suffix blank (replace_byte blank 0 49) 0 64 1 1.
Proof.
  intros blank (Digits&_). specialize (Digits 0%nat ltac:(lia)).
  vm_compute in Digits. discriminate.
Qed.
Print Assumptions wrong_direction.
