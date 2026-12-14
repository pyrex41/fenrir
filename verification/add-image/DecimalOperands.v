(* Commutativity makes swapped inputs invisible in the sum. Check
   operand identity before evaluation, while the two positions survive. *)
Require Import Link CaptureWire LivePacket LiveInitial DecimalCaptured.

Theorem readback_injective a b x y :
  readback a b = readback x y -> a = x /\ b = y.
Proof.
  unfold readback. rewrite live_restored.
  unfold live_initial. intro H. injection H. auto.
Qed.

Corollary swapped_readback a b :
  a <> b -> readback a b <> readback b a.
Proof.
  intros Different Eq. exact (Different (proj1 (readback_injective _ _ _ _ Eq))).
Qed.
Print Assumptions readback_injective.
Print Assumptions swapped_readback.
