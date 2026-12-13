(* The same little-endian bytes for either pair shape. This proves
   neither access atomicity nor permission to issue the transaction. *)
Require Import Link AddFlag Image Application FrameBytes.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 SailData.
Import Defs.
Open Scope Z.

Theorem split_store (n k:nat) (m:memory) p x y :
  0 <= x < 256 ^ Z.of_nat n ->
  store (n+k) m p (x + 256 ^ Z.of_nat n * y) =
  store k (store n m p x) (p + Z.of_nat n) y.
Proof.
  revert m p x. induction n; intros m p x B.
  - change (0 <= x < 1) in B.
    assert (x=0) by lia. subst x.
    change (store k m p (0+1*y) = store k m (p+0) y).
    now rewrite Z.add_0_r,Z.mul_1_l,Z.add_0_l.
  - rewrite Nat2Z.inj_succ, Z.pow_succ_r in * by lia.
    change (S n + k)%nat with (S (n+k)).
    cbn [store].
    replace (x + 256 * 256 ^ Z.of_nat n * y) with
      (x + (256 ^ Z.of_nat n * y)*256) by ring.
    rewrite Z.mod_add,Z.div_add by lia.
    replace (p + Z.succ (Z.of_nat n)) with (p+1+Z.of_nat n) by lia.
    apply IHn. split; [apply Z.div_pos;lia|apply Z.div_lt_upper_bound;lia].
Qed.

Theorem same_bytes (m:memory) p (x y:mword 64) :
  store 16 m p (bv_unsigned (joined_data false x y)) =
  store 8 (store 8 m p (bv_unsigned x)) (p+8) (bv_unsigned y).
Proof.
  rewrite pair_bytes. apply (split_store 8 8).
  exact (bv_unsigned_in_range 64 x).
Qed.

Definition packed_report l m :=
  store 8 (store 16 m (spill l)
    (bv_unsigned (joined_data false (Z_to_bv 64 1) (Z_to_bv 64 caller)))) slot message.

Corollary reporter_layout l m : packed_report l m = reporter_bytes l m.
Proof. unfold packed_report. rewrite same_bytes. reflexivity. Qed.

Theorem packed_frame l x y m : valid l x y ->
  let p := spill l in let out := packed_report l m in
  load 8 out p = 1 /\ load 8 out (p+8) = caller /\ load 8 out slot = message /\
  (forall q, (q < p \/ p+16 <= q) -> (q < slot \/ slot+8 <= q) -> out q = m q).
Proof.
  intro L. rewrite reporter_layout.
  destruct (report_frame _ _ _ m L) as (_&_&_&A&B&C&F&_). auto.
Qed.
Print Assumptions split_store.
Print Assumptions same_bytes.
Print Assumptions reporter_layout.
Print Assumptions packed_frame.
