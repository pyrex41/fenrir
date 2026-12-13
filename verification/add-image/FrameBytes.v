(* Byte-level specification of the spill, location write and reload.
   Refinement by Sail's memory system is an independent obligation. *)
Require Import Link AddFlag Image Loaded Application.
Open Scope Z_scope.

Definition memory := Z -> Z.
Definition replace_byte (m:memory) p b : memory :=
  fun q => if q =? p then b else m q.

Fixpoint store (n:nat) (m:memory) p v : memory :=
  match n with
  | O => m
  | S k => store k (replace_byte m p (v mod 256)) (p+1) (v/256)
  end.

Fixpoint load (n:nat) (m:memory) p : Z :=
  match n with
  | O => 0
  | S k => m p + 256 * load k m (p+1)
  end.

Lemma unchanged n m p v q :
  q < p \/ p + Z.of_nat n <= q -> store n m p v q = m q.
Proof.
  revert m p v. induction n;intros m p v H; [reflexivity|].
  cbn [store]. rewrite IHn by lia. unfold replace_byte.
  destruct (Z.eqb_spec q p); [lia|reflexivity].
Qed.

Lemma readback n m p v :
  0 <= v < 256 ^ Z.of_nat n -> load n (store n m p v) p = v.
Proof.
  revert m p v. induction n;intros m p v H.
  - change (0 <= v < 1) in H. cbn. lia.
  - rewrite Nat2Z.inj_succ,Z.pow_succ_r in H by lia.
    cbn [store load]. rewrite unchanged by lia.
    rewrite IHn by (split; [apply Z.div_pos;lia|apply Z.div_lt_upper_bound;lia]).
    unfold replace_byte. rewrite Z.eqb_refl. pose proof (Z.div_mod v 256 ltac:(lia)). lia.
Qed.

Lemma load_frame n k m p q v :
  q + Z.of_nat n <= p \/ p + Z.of_nat k <= q ->
  load n (store k m p v) q = load n m q.
Proof.
  revert q. induction n;intros q H; [reflexivity|].
  cbn [load]. rewrite unchanged by lia. rewrite IHn by lia. reflexivity.
Qed.

Definition writable l a :=
  stack l - 640 <= a < stack l \/
  exists b, load_byte loads a = Some (6,b).

Definition word_ok l p v :=
  0 <= p /\ p + 8 <= modulus /\ p mod 8 = 0 /\ 0 <= v < modulus /\
  forall i, 0 <= i < 8 -> writable l (p+i).

Lemma slot_ok l : word_ok l slot message.
Proof.
  unfold word_ok,slot,message,modulus.
  repeat split; try reflexivity; try lia.
  intros i H. right. assert (i = 0 \/ i = 1 \/ i = 2 \/ i = 3 \/
    i = 4 \/ i = 5 \/ i = 6 \/ i = 7) by lia.
  destruct H0 as [->|[->|[->|[->|[->|[->|[->| ->]]]]]]];exists 0;vm_compute;reflexivity.
Qed.

Definition spill l := stack l - 32.
Definition reporter_bytes l m :=
  store 8 (store 8 (store 8 m (spill l) 1) (spill l+8) caller) slot message.

Theorem report_frame l x y m : valid l x y ->
  let p := spill l in let out := reporter_bytes l m in
  word_ok l p 1 /\ word_ok l (p+8) caller /\ word_ok l slot message /\
  load 8 out p = 1 /\ load 8 out (p+8) = caller /\ load 8 out slot = message /\
  (forall q, (q < p \/ p+16 <= q) -> (q < slot \/ slot+8 <= q) -> out q = m q) /\
  (forall q, cmd l <= q < cmd l + 129 -> out q = m q) /\
  (forall q, 0 <= q < 0x1063d8 -> out q = m q).
Proof.
  intros (_&_&C&D&Lo&A&Hi&Sep&_) p out.
  assert (B: p mod 16 = 0) by (unfold p,spill;rewrite Zminus_mod,A;reflexivity).
  pose proof (Z.div_mod p 16 ltac:(lia)) as K.
  assert (E:p mod 8 = 0) by (apply Z.mod_divide; [lia|exists (2*(p/16));lia]).
  assert (F:(p+8) mod 8 = 0) by (rewrite Zplus_mod,E;reflexivity).
  assert (L:0x120000 <= p /\ p+32 = stack l) by (unfold p,spill;lia).
  assert (U:forall q, (q < p \/ p+16 <= q) -> (q < slot \/ slot+8 <= q) -> out q = m q).
  { intros q Q R. unfold out,reporter_bytes. fold p.
    repeat rewrite unchanged by (change (Z.of_nat 8) with 8;lia). reflexivity. }
  split.
  - unfold word_ok. repeat split;try lia. intros i I. left. lia.
  - split.
    + unfold word_ok,caller. repeat split; try lia;try (unfold modulus;lia).
      intros i I. left. lia.
    + split; [apply slot_ok|]. unfold out,reporter_bytes. fold p.
      split.
      * rewrite load_frame by (unfold slot;change (Z.of_nat 8) with 8;lia).
        rewrite load_frame by (change (Z.of_nat 8) with 8;lia).
        apply readback. change (0 <= 1 < modulus). unfold modulus. lia.
      * split.
        -- rewrite load_frame by (unfold slot;change (Z.of_nat 8) with 8;lia).
           apply readback. change (0 <= caller < modulus). unfold caller,modulus. lia.
        -- split.
           ++ apply readback. change (0 <= message < modulus). unfold message,modulus. lia.
           ++ split; [exact U|]. split;intros q Q;apply U; unfold slot;lia.
Qed.
Print Assumptions readback.
Print Assumptions report_frame.
