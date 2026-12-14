(* The two pair stores leave four consecutive 64-bit stack slots.
   The three heap stores must preserve every one of them. *)
Require Import Link FrameBytes DecimalRuntimeFrame.
Open Scope Z_scope.

Definition heap_saved m fp lr work info :=
  store 8 (store 8 (store 8 (store 8 m 0x13ffe0 fp) 0x13ffe8 lr)
    0x13fff0 work) 0x13fff8 info.

Definition heap_slots m fp lr work info :=
  load 8 m 0x13ffe0 = fp /\ load 8 m 0x13ffe8 = lr /\
  load 8 m 0x13fff0 = work /\ load 8 m 0x13fff8 = info.

Lemma heap_saved_frame m fp lr work info :
  runtime_frame m (heap_saved m fp lr work info).
Proof.
  unfold heap_saved.
  do 3 (eapply runtime_frame_trans;[|apply heap_and_stack_frame;right;lia]).
  apply heap_and_stack_frame. right. lia.
Qed.

Lemma heap_saved_exact m fp lr work info :
  0 <= fp < 2^64 -> 0 <= lr < 2^64 ->
  0 <= work < 2^64 -> 0 <= info < 2^64 ->
  heap_slots (heap_saved m fp lr work info) fp lr work info.
Proof.
  intros F L W I. unfold heap_slots,heap_saved. repeat split.
  all: repeat (rewrite load_frame by (left;lia)).
  all: apply readback; assumption.
Qed.

Lemma heap_fields_slots m start size fp lr work info :
  heap_slots m fp lr work info ->
  heap_slots (heap_fields m start size) fp lr work info.
Proof.
  unfold heap_slots,heap_fields. intro Slots.
  repeat (rewrite load_frame by (right;lia)). exact Slots.
Qed.

Theorem heap_memory_result m fp work start size :
  0 <= fp < 2^64 -> 0 <= work < 2^64 ->
  let out := heap_fields (heap_saved m fp 0x1000e8 work 0x108000) start size in
  runtime_frame m out /\ heap_slots out fp 0x1000e8 work 0x108000.
Proof.
  intros F W out. unfold out. split.
  - eapply runtime_frame_trans;[apply heap_saved_frame|apply heap_fields_frame].
  - apply heap_fields_slots. apply heap_saved_exact;lia.
Qed.
Print Assumptions heap_memory_result.
