(* Address and value refinement at the reporter boundary. The memory
   transaction itself is still a Sail computation with possible faults. *)
Require Import Link CheckedAdd AddFlag Image Application FrameBytes.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 SailArithmetic SailJoin SailInvoke SailProgram
  SailOverflow SailCall SailFetch SailTransfer SailData SailBytes.
Import Defs.
Open Scope Z.

Definition down (sp:mword 64) := add_vec sp (Ox"FFFFFFFFFFFFFFF0").
Definition up (p:mword 64) := add_vec p (Ox"0000000000000010").

Lemma pointers l x y : valid l x y ->
  let p := down (frame l) in
  bv_unsigned p = spill l /\ bv_unsigned p mod 16 = 0 /\
  bv_unsigned (add_vec_int p 0) = spill l /\
  bv_unsigned (add_vec_int p 8) = spill l + 8 /\ up p = frame l.
Proof.
  intros L p. destruct (frame_ok _ _ _ L) as (A&B).
  rewrite word_unsigned in A. destruct L as (_&_&_&_&Lo&Align&Hi&_).
  unfold modulus in Hi.
  assert (H:bv_unsigned p = spill l).
  { change (bv_unsigned (bv_add (frame l) (Z_to_bv 64 18446744073709551600)) = spill l).
    rewrite bv_add_unsigned,A.
    change (bv_wrap 64 (stack l - 16 + 18446744073709551600) = spill l).
    replace (stack l - 16 + 18446744073709551600) with (spill l + bv_modulus 64)
      by (change (bv_modulus 64) with 18446744073709551616;unfold spill;lia).
    rewrite bv_wrap_add_modulus_1. apply bv_wrap_small.
    change (0 <= spill l < 18446744073709551616). unfold spill. lia. }
  rewrite H. split; [reflexivity|]. split.
  - unfold spill. rewrite Zminus_mod,Align. reflexivity.
  - change (bv_unsigned (bv_add p (Z_to_bv 64 0)) = spill l /\
      bv_unsigned (bv_add p (Z_to_bv 64 8)) = spill l + 8 /\
      bv_add p (Z_to_bv 64 16) = frame l).
    assert (step:forall n, 0 <= n <= 16 ->
      bv_unsigned (bv_add p (Z_to_bv 64 n)) = spill l + n).
    { intros n N. rewrite bv_add_unsigned,H,Z_to_bv_unsigned.
      rewrite (bv_wrap_small 64 n) by (change (0 <= n < 18446744073709551616);lia).
      apply bv_wrap_small. change (0 <= spill l+n < 18446744073709551616).
      unfold spill. lia. }
    rewrite (step 0),(step 8) by lia. split; [lia|]. split; [reflexivity|].
    apply bv_eq. rewrite (step 16),A by lia. unfold spill. lia.
Qed.
Print Assumptions pointers.

Definition report_store (pair:bool) (m:memory) (p a b:mword 64) :=
  let saved := if pair then
    store 16 m (bv_unsigned p) (bv_unsigned (joined_data false a b))
  else
    store 8 (store 8 m (bv_unsigned (add_vec_int p 0)) (bv_unsigned a))
      (bv_unsigned (add_vec_int p 8)) (bv_unsigned b) in
  store 8 saved (bv_unsigned (add_vec (Ox"0000000000108000") (Ox"0000000000000058")))
    message.

Definition report_load (pair:bool) (m:memory) (p:mword 64) :=
  if pair then split_data false (Z_to_bv 128 (load 16 m (bv_unsigned p)))
  else (Z_to_bv 64 (load 8 m (bv_unsigned (add_vec_int p 0))),
        Z_to_bv 64 (load 8 m (bv_unsigned (add_vec_int p 8)))).

Lemma reload l x y m : valid l x y ->
  load 16 (reporter_bytes l m) (spill l) =
  bv_unsigned (joined_data false (Z_to_bv 64 1) (Z_to_bv 64 caller)).
Proof.
  intros (_&_&_&_&Lo&_). rewrite <- reporter_layout. unfold packed_report.
  rewrite load_frame by (unfold spill,slot; change (Z.of_nat 8) with 8;lia).
  apply readback. exact (bv_unsigned_in_range 128 _).
Qed.
Print Assumptions reload.

Theorem spill_layout l x y m (save_pair load_pair:bool) :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (invoke (SailJoin.word x) (SailJoin.word y) (frame l)) in
  (exists last, path last) /\
  forall last, path last ->
    let a := register_lookup R1 last in let b := register_lookup R30 last in
    let sp := register_lookup SP_EL0 last in let p := down sp in
    let out := report_store save_pair m p a b in
    fetched last (at_body 8) /\
    bv_unsigned p = spill l /\ bv_unsigned p mod 16 = 0 /\
    out = reporter_bytes l m /\ report_load load_pair out p = (a,b) /\ up p = sp.
Proof.
  intros L X Y O path.
  assert (V:overflow_bit (sint (SailJoin.word x)) (sint (SailJoin.word y)) = true)
    by (now rewrite (embed _ X),(embed _ Y)).
  destruct (report_entry _ _ (frame l) V) as (E&H). split; [exact E|].
  intros last T. destruct (H _ T) as (_&S&A&B&F).
  cbv zeta. rewrite S,A,B.
  destruct (pointers _ _ _ L) as (P&Align&Low&High&U).
  split; [exact F|]. split; [exact P|]. split; [exact Align|].
  assert (Saved:report_store save_pair m (down (frame l))
    (Ox"0000000000000001") (Ox"0000000000102A48") = reporter_bytes l m).
  { unfold report_store. destruct save_pair.
    - rewrite P,same_bytes. reflexivity.
    - rewrite Low,High. reflexivity. }
  rewrite Saved. split; [reflexivity|]. split; [|exact U].
  unfold report_load. destruct load_pair.
  - rewrite P,(reload _ _ _ _ L),Z_to_bv_bv_unsigned,packed_round_trip. reflexivity.
  - destruct (report_frame _ _ _ m L) as (_&_&_&C&D&_).
    rewrite Low,High,C,D. reflexivity.
Qed.
Print Assumptions spill_layout.
