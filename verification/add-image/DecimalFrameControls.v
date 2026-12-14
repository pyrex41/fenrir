(* Writing the heap base one word too early destroys the pointer to
   the input. This is observable even for a sum of zero. *)
Require Import Link FrameBytes CallerBytes InputRead DecimalRuntimeFrame.
Open Scope Z_scope.

Lemma command_pointer_preserved m after :
  runtime_frame m after -> load 8 after 0x108000 = load 8 m 0x108000.
Proof.
  intro F. apply load_preserved_range. intros q Q. apply F. left. exact Q.
Qed.

Theorem rejects_wrong_heap_offset m value :
  0 <= value < 2^64 -> value <> load 8 m 0x108000 ->
  ~ runtime_frame m (store 8 m 0x108000 value).
Proof.
  intros Bounds Different F. apply Different.
  pose proof (command_pointer_preserved _ _ F) as H.
  rewrite FrameBytes.readback in H;[exact H|].
  change (0 <= value < 18446744073709551616). exact Bounds.
Qed.

Theorem rejects_cleared_command m :
  points_to_input m -> ~ runtime_frame m (store 8 m 0x108000 0).
Proof.
  intro P. apply rejects_wrong_heap_offset;[split;[lia|apply Z.pow_pos_nonneg;lia]|].
  change (load 8 m 0x108000 = 0x131000) in P. rewrite P. discriminate.
Qed.
Print Assumptions rejects_wrong_heap_offset.
Print Assumptions rejects_cleared_command.
