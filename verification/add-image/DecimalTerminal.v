(* Branch selection is determined by the fetched instruction. Neither
   a predicted status nor a source classification occurs in terminal_run. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes QuietMemory DecimalWords DecimalFetch DecimalEntry
  DecimalReport DecimalOverflow DecimalOutcome DecimalAnsweredExit
  DecimalSuccessRun DecimalDiagnosticRun DecimalExitProjection DecimalQuietScratch.
Require DecimalImage.
Import Defs.
Open Scope Z.

Definition terminal_run write rs ram last out bytes :=
  successful_run write rs ram last out bytes \/
  exists trace chunks, diagnostic_run write rs ram last out trace chunks /\
    bytes = List.concat chunks.

Lemma exclusive_entry write rs ram first header mem chunk :
  enter_digits rs first -> reported write ram rs header mem chunk -> False.
Proof.
  intros (a&b&(r&s&t&Reserve&_)&_) (c&(u&v&Header&_)&_).
  assert (A:decimal_fetch rs (decimal_word 21)) by exact (proj1 Reserve).
  assert (B:decimal_fetch rs (decimal_word 43)) by exact (proj1 Header).
  unfold decimal_fetch in A,B. rewrite A in B. vm_compute in B. discriminate.
Qed.

Theorem terminal_result write x y ram status chunks rs :
  returned_outcome write x y ram status chunks rs ->
  (exists last out bytes, terminal_run write rs ram last out bytes) /\
  forall last out bytes, terminal_run write rs ram last out bytes ->
    bytes = List.concat chunks /\
    uint (register_lookup R0 last) = status /\
    observe_exit (exit_projection last) = Some (0x1029c4,94,status,-48,true) /\
    load 8 out DecimalImage.slot = load 8 ram DecimalImage.slot /\
    log_level out = log_level ram.
Proof.
  intros [(_&->&->&First&Loop)|(_&->&_&Diag&Overflow)].
  - destruct (success_result _ _ _ _ First Loop) as ((last&out&b&Run)&All).
    split;[exists last,out,b;now left|].
    intros l m bytes [S|(trace&cs&D&_)].
    + destruct (All l m bytes S) as (Exact&((_&R&_)&Exit)&Frame).
      split;[cbn [List.concat];now rewrite List.app_nil_r|].
      split;[rewrite R;reflexivity|]. exact (conj Exit Frame).
    + destruct First as (f&F).
      destruct D as (h&mem&chunk&p&s&buf&c&t&sent&after&second&released&H&_).
      exfalso. eapply exclusive_entry;[exact F|exact H].
  - destruct (diagnostic_result _ _ _ Overflow) as ((last&out&trace&cs&Run)&All).
    split.
    + exists last,out,(List.concat cs). right. exists trace,cs. auto.
    + intros l m bytes [S|(tr&parts&D&->)].
      * destruct (proj1 Overflow) as (h&mem&chunk&H).
        destruct S as (f&done&sign&buf&sent&after&released&F&_).
        exfalso. eapply exclusive_entry;[exact F|exact H].
      * destruct (All l m tr parts D) as (->&_&App&(_&R&_)&Exit).
        split;[now rewrite App,Diag|]. split;[rewrite R;reflexivity|].
        split;[exact Exit|now split].
Qed.
Print Assumptions terminal_result.
