(* A single relation for both outcomes, with no input classification. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes SailCall Segment EntryMemory DecimalFetch
  DecimalInRange DecimalCallEntry DecimalBodyInvoke DecimalBodyRoute DecimalRestore
  DecimalDispatch DecimalOutcome DecimalReporterRun DecimalRamPaths DecimalClassified.
Import Defs.
Open Scope Z.

Definition body_run start ram ret out :=
  (normal_path start ret /\ out = ram) \/
  exists report, overflow_prefix start report /\ reporter_run report ram ret out.

Definition call_run rs ram last out :=
  exists start ret, follows_segment regstate call_steps rs start /\
    body_run start ram ret out /\ dispatch ret last.

Lemma exclusive_body start ret report :
  entry_state start -> normal_path start ret -> overflow_prefix start report -> False.
Proof.
  intros Entry (s&Open&(a&b&c&d&e&F&_)) (t&Other&(u&v&Step&_)).
  apply (loaded_prefix _ _ Entry) in Open,Other. subst s t.
  assert (G:decimal_fetch (selected start) (at_body 3)) by exact (proj1 Step).
  change (decimal_fetch (selected start) (at_body 6)) in F.
  unfold decimal_fetch in F,G. rewrite G in F. vm_compute in F. discriminate.
Qed.

Theorem call_result write x y ram status chunks rs :
  pair_call_ready x y rs -> ram_call write x y ram status chunks rs ->
  (exists last out, call_run rs (link_ram ram) last out) /\
  forall last out, call_run rs (link_ram ram) last out ->
    out = dispatch_memory x y ram /\ returned_outcome write x y out status chunks last.
Proof.
  intros Ready Cases.
  destruct (segment_result _ _ _ _ (pair_call x y rs Ready)) as ((start&Start)&Enter).
  destruct Cases as [(_&Eq&Normal)|(_&_&Bad)].
  - apply (proj2 (segment_compose _ _ _ _ _)) in Normal.
    pose proof (proj2 (segment_result _ _ _ _ Normal)) as K. split.
    + destruct (K start Start) as ((ret&R)&All).
      destruct (proj1 (All ret R)) as (last&D).
      exists last,(link_ram ram),start,ret. split;[exact Start|].
      split;[left;now split|exact D].
    + intros last out (s&r&S&[(N&->)|(report&O&Run)]&D).
      * split;[symmetry;exact Eq|]. rewrite <- Eq.
        exact (proj2 (proj2 (K s S) r N) last D).
      * destruct (proj1 (K s S)) as (ret&N).
        exfalso. exact (exclusive_body _ _ _ (proj1 (proj2 (Enter s S))) N O).
  - apply (proj2 (segment_compose _ _ _ _ _)) in Bad.
    pose proof (proj2 (segment_result _ _ _ _ Bad)) as K. split.
    + destruct (K start Start) as ((report&O)&All).
      destruct (reporter_result _ _ _ _ _ (proj2 (All report O))) as ((ret&out&R)&After).
      destruct (After ret out R) as (_&_&(last&D)&_).
      exists last,out,start,ret. split;[exact Start|].
      split;[right;exists report;now split|exact D].
    + intros last out (s&r&S&[(N&_)|(report&O&Run)]&D).
      * destruct (proj1 (K s S)) as (u&U).
        exfalso. exact (exclusive_body _ _ _ (proj1 (proj2 (Enter s S))) N U).
      * destruct (proj2 (K s S) report O) as (_&M).
        destruct (proj2 (reporter_result _ _ _ _ _ M) r out Run) as (Eq&_&_&Next).
        split;[exact Eq|]. rewrite Eq. exact (Next last D).
Qed.
Print Assumptions call_result.
