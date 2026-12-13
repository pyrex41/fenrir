(* Check the data model against two concrete mistakes in the compiler
   proof: using virtual addresses directly, and aliasing the saved words. *)
Require Import Link Image Application FrameBytes SailBacking SailRam SailBoundaries.
Open Scope Z_scope.

Lemma missing_mapping x y :
  let l := sample_layout x y in
  let out := updated shifted l (fun _ => 0) in
  load 8 out (spill l) = 0 /\
  load 8 (view shifted out) (spill l) = 1 /\
  load 8 (view shifted out) (spill l + 8) = caller /\
  load 8 (view shifted out) slot = message.
Proof.
  intros l out. destruct (two_views x y) as (L&_&M).
  destruct (restored_words _ _ _ _ (fun _ => 0) L M) as (A&B&C&_).
  split; [vm_compute;reflexivity|]. split;[exact A|now split].
Qed.

Lemma alias_location l x y mapping :
  valid l x y -> report_map mapping l ->
  forall addr, slot <= addr < slot + 8 -> mapping addr <> mapping (spill l).
Proof.
  intros (_&_&_&_&Bound&_) (S&_&C) addr Range Wrong.
  destruct C as (_&_&_&Inside&Outside).
  assert (Lo: slot+8 <= spill l) by (unfold slot,spill in *;lia).
  assert (D: mapping addr < mapping slot \/ mapping slot + 8 <= mapping addr).
  { rewrite Wrong. apply Outside. now right. }
  specialize (Inside (addr-slot) ltac:(lia)).
  replace (slot+(addr-slot)) with addr in Inside by lia. lia.
Qed.
Print Assumptions missing_mapping.
Print Assumptions alias_location.
