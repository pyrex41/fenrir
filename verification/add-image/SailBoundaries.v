(* The local layout predicate alone cannot imply an identity mapping.
   A 64-bit stack value can exceed the model's physical address width. *)
Require Import Link AddFlag Image Application FrameBytes SailBacking SailRam.
Open Scope Z_scope.

Definition sample_layout x y :=
  Launch 0x108000 0x131000 0x140000 0x1000f0 (Request.request x y).
Definition high_layout x y :=
  Launch 0x108000 0x131000 (2^56+640) 0x1000f0 (Request.request x y).
Definition shifted (q:Z) := q+4096.

Theorem two_views x y :
  let l := sample_layout x y in
  valid l x y /\ report_map (fun q => q) l /\ report_map shifted l.
Proof.
  unfold valid,report_map,shifted,sample_layout,spill,slot,modulus.
  cbn [info resume stack cmd input].
  split; [repeat split; try reflexivity;try lia|].
  split; (split;[|split]); first [apply flat_word|apply shifted_word];try reflexivity;lia.
Qed.

Theorem unbacked_layout x y :
  let l := high_layout x y in valid l x y /\ ~report_map (fun q => q) l.
Proof.
  unfold high_layout,valid,modulus. cbn [info resume stack cmd input].
  split;[repeat split;try reflexivity;try lia|].
  intros ((_&H&_)&_). unfold spill in H. cbn [stack] in H. lia.
Qed.

Lemma overlap l mapping : report_map mapping l ->
  mapping (spill l+8) <> mapping (spill l).
Proof.
  intros (H&_&_) Same. exact (alias_rejected mapping _ _ (or_intror (Z.le_refl _)) Same H).
Qed.
Print Assumptions two_views.
Print Assumptions unbacked_layout.
Print Assumptions overlap.
