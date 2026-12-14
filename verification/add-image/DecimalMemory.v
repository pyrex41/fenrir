(* Load the request and its pointer over the decimal image. *)
Require Import SailStdpp.Base armv9_types armv9 Link CheckedAdd AddFlag FrameBytes
  Request EntryBuffer InputRead BufferReady DecimalImage DecimalLoaded DecimalStrings.
From stdpp.bitvector Require Import definitions.
Import Defs.
Open Scope Z.

Definition decimal_command_region x y (p:Z) :=
  if (0x131000 <=? p) && (p <? 0x131000 + 129)
  then List.nth (Z.to_nat (p-0x131000)) (Request.request x y) 0
  else decimal_image_ram p.
Definition decimal_wrapper_ram x y :=
  store 8 (decimal_command_region x y) (uint info_slot) (uint cmd_pointer).

Lemma decimal_wrapper_info x y : points_to_input (decimal_wrapper_ram x y).
Proof.
  unfold points_to_input,decimal_wrapper_ram. apply readback.
  change (0 <= 0x131000 < 18446744073709551616). lia.
Qed.
Print Assumptions decimal_wrapper_info.

Lemma decimal_wrapper_request x y : I64 x -> I64 y -> request_buffer x y (decimal_wrapper_ram x y).
Proof.
  intros X Y. unfold request_buffer.
  apply readback_exact;[exact (proj1 (Request.placement x y X Y))|].
  intros i L. change (decimal_wrapper_ram x y (0x131000 + Z.of_nat i) =
    List.nth i (Request.request x y) 0).
  unfold decimal_wrapper_ram. rewrite unchanged.
  - unfold decimal_command_region.
    assert (A:(0x131000 <=? 0x131000 + Z.of_nat i) = true) by (apply Z.leb_le;lia).
    assert (B:(0x131000 + Z.of_nat i <? 0x131000 + 129) = true) by (apply Z.ltb_lt;lia).
    rewrite A,B. replace (0x131000 + Z.of_nat i - 0x131000) with (Z.of_nat i) by lia.
    now rewrite Nat2Z.id.
  - right. change (0x108000 + 8 <= 0x131000 + Z.of_nat i). lia.
Qed.
Print Assumptions decimal_wrapper_request.

Lemma decimal_low x y q : q < 0x108000 ->
  decimal_wrapper_ram x y q = decimal_image_ram q.
Proof.
  intro Q. unfold decimal_wrapper_ram. rewrite unchanged.
  - unfold decimal_command_region.
    rewrite (proj2 (Z.leb_gt 0x131000 q) ltac:(lia)). reflexivity.
  - left. exact Q.
Qed.

Lemma decimal_wrapper_strings x y : decimal_strings (decimal_wrapper_ram x y).
Proof.
  split; intros q Q; apply decimal_low.
  - unfold DecimalLoaded.app in Q. lia.
  - change (message <= q < message + 47) in Q. unfold message in Q. lia.
Qed.
Print Assumptions decimal_wrapper_strings.
