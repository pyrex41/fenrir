(* Recover the actual byte trace and final return of the overflow path. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import Link FrameBytes Segment SailOpening SailGuarded SailRetry SailReporter
  SailStackRequests SailWordStep ScanTotal ScanTrace DecimalWords DecimalMust DecimalReplies
  DecimalLocationFinish DecimalLocationDecode DecimalScanStart DecimalScanEntry
  DecimalScanIteration DecimalScanLength DecimalAfterHeader DecimalReport
  DecimalFailureExit DecimalOne DecimalOverflow DecimalAnsweredExit.
Require DecimalApplication DecimalGraduation.
Import Defs.
Open Scope Z.

Definition locate ram page start out :=
  exists z loaded u,
    sexec page (write_reg __BranchTaken false) z tt /\
    answered (reset z) ram
      (__DecodeA64 (uint (register_lookup _PC page)) (decimal_word 47)) loaded out tt /\
    increment loaded u /\ start_count u start.

Lemma locate_all write ram first page :
  scan_report write ram first page ->
  (exists start out, locate ram page start out) /\
  forall start out, locate ram page start out ->
    out = ram /\ all_scans regstate (iteration out)
      (complete_diagnostic write out first) start (List.app DecimalApplication.site (cons 0 nil)).
Proof.
  intros (_&(z&Z)&Read).
  assert (M:forall v, sexec page (write_reg __BranchTaken false) v tt ->
    must (__DecodeA64 (uint (register_lookup _PC page)) (decimal_word 47))
      (reset v) ram (fun s out _ =>
        out = ram /\ (exists u, increment s u) /\
        forall u, increment s u -> (exists last, start_count u last) /\
          forall last, start_count u last ->
            all_scans regstate (iteration out) (complete_diagnostic write out first)
              last (List.app DecimalApplication.site (cons 0 nil)))).
  { intros v V. eapply must_stage;[exact (Read v V)|].
    intros s m (((_&d&G&Eq)&Load)&(Next&Advance)&All).
    eapply must_load;[exact (Load d G Eq)|]. split;[reflexivity|].
    split;[exact Next|]. intros u U. exact (conj (proj1 (Advance u U)) (All u U)). }
  split.
  - destruct (answered_all _ _ _ _ _ (M z Z)) as ((s&out&[]&R)&All).
    destruct (All s out tt R) as (_&(u&U)&K).
    destruct (proj1 (K u U)) as (last&L).
    exists last,out,z,s,u. exact (conj Z (conj R (conj U L))).
  - intros last out (v&s&u&V&R&U&L).
    destruct (proj2 (answered_all _ _ _ _ _ (M v V)) s out tt R)
      as (Eq&_&K). exact (conj Eq (proj2 (K u U) last L)).
Qed.

Definition diagnostic_run write rs ram last out trace chunks :=
  exists header mem first page start bytes counted trimmed sent after second released,
    reported write ram rs header mem first /\
    follows_segment regstate (cons page_step nil) header page /\
    locate mem page start bytes /\
    run_scan regstate (iteration bytes) start trace counted /\
    trim counted trimmed /\ location_sent write bytes trimmed sent after second /\
    follows_segment regstate (cons decimal_one_instr nil) sent released /\
    exit_run_from released after last out /\ chunks = cons first (cons second nil).

Theorem diagnostic_result write rs ram :
  overflow_report write ram rs ->
  (exists last out trace chunks, diagnostic_run write rs ram last out trace chunks) /\
  forall last out trace chunks, diagnostic_run write rs ram last out trace chunks ->
    out = ram /\ trace = List.app DecimalApplication.site (cons 0 nil) /\
    List.concat chunks = DecimalGraduation.diagnostic /\
    exit_seen (Ox"0000000000000001") last.
Proof.
  intros ((h&m&f&H)&All). split.
  - destruct (All h m f H) as (_&Page).
    destruct (segment_result _ _ _ _ Page) as ((p&P)&Read).
    destruct (locate_all _ _ _ _ (Read p P)) as ((s&bytes&L)&Scan).
    destruct (scan_exists _ _ _ _ _ (proj2 (Scan s bytes L))) as (c&C&(t&T)&Send).
    destruct (Send t T) as ((sent&after&second&W)&Finish).
    destruct (Finish sent after second W) as (_&_&Return).
    destruct (segment_result _ _ _ _ Return) as ((released&R)&Exit).
    destruct (proj1 (answered_exit _ _ _ (Exit released R))) as (last&out&E).
    exists last,out,(List.app DecimalApplication.site (cons 0 nil)),(cons f (cons second nil)),
      h,m,f,p,s,bytes,c,t,sent,after,second,released.
    exact (conj H (conj P (conj L (conj C (conj T (conj W (conj R (conj E eq_refl)))))))).
  - intros last out trace chunks
      (header&mem&first&p&s&bytes&c&t&sent&after&second&released&A&P&L&C&T&W&R&E&->).
    destruct (All header mem first A) as (Mem&Page).
    pose proof (proj2 (segment_result _ _ _ _ Page) p P) as Read.
    destruct (proj2 (locate_all _ _ _ _ Read) s bytes L) as (Same&Scan).
    destruct (scan_unique_trace _ _ _ _ _ _ C _ Scan) as (Trace&_&Send).
    destruct (proj2 (Send t T) sent after second W) as (Unchanged&App&Return).
    pose proof (proj2 (segment_result _ _ _ _ Return) released R) as Exit.
    destruct (proj2 (answered_exit _ _ _ Exit) last out E) as (Eq&Seen).
    split;[now rewrite Eq,Unchanged,Same,Mem|]. split;[exact Trace|].
    split;[cbn [List.concat];now rewrite List.app_nil_r|exact Seen].
Qed.
Print Assumptions diagnostic_result.
