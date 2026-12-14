(* The bytes described by a decimal suffix frame are exactly its payload. *)
Require Import Link CheckedAdd AddFlag FrameBytes DecimalDigits DecimalFrame DiagnosticBytes.
From Coq Require Import Lia List ZArith.
Import ListNotations.
Open Scope Z_scope.

Lemma bytes_of_indexed_payload (ram:memory) cursor bs :
  (forall i, (i < List.length bs)%nat ->
    ram (cursor + Z.of_nat i) = List.nth i bs 0) ->
  DiagnosticBytes.bytes ram cursor (List.length bs) = bs.
Proof.
  revert cursor.
  induction bs as [|b bs IH]; intros cursor Data; [reflexivity|].
  cbn [List.length DiagnosticBytes.bytes].
  assert (Head : ram cursor = b).
  { specialize (Data 0%nat ltac:(cbn; lia)). cbn [List.nth] in Data.
    rewrite Z.add_0_r in Data. exact Data. }
  rewrite Head. f_equal.
  apply IH. intros i Bound.
  specialize (Data (S i) ltac:(cbn [List.length]; lia)).
  cbn [List.nth] in Data.
  replace (cursor + Z.of_nat (S i)) with ((cursor + 1) + Z.of_nat i) in Data by lia.
  exact Data.
Qed.

Theorem suffix_frame_bytes initial ram endp cursor bs :
  suffix_frame initial ram endp cursor bs ->
  DiagnosticBytes.bytes ram cursor (List.length bs) = bs.
Proof.
  intros (_&Data&_).
  apply bytes_of_indexed_payload. exact Data.
Qed.
Print Assumptions suffix_frame_bytes.

Theorem decimal_output_length z :
  I64 z -> (0 < List.length (decimal_output z) <= 20)%nat.
Proof.
  intro I. split; [|exact (proj2 (signed_digits_exact z I))].
  unfold decimal_output. rewrite app_length,map_length,rev_length.
  unfold magnitude_digits. destruct (z =? 0) eqn:E.
  - cbn [List.length]. lia.
  - apply Z.eqb_neq in E.
    assert (NZ : (signed_magnitude z =? 0) = false).
    { apply Z.eqb_neq. unfold signed_magnitude. destruct (z <? 0);lia. }
    cbn [decimal_digits]. rewrite NZ. cbn [List.length]. lia.
Qed.
Print Assumptions decimal_output_length.
