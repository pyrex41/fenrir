Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs. Open Scope Z.
Require Import SailStackPath SailGpr FrameBytes SailArithmetic SailLabels SailStage SailAccess SailTranslate SailWordStep
  SailActions SailFinish SailStackRequests SailIssue SailStore SailThree.
Require Import SailFields SailRam.
Require Import SailCall SailDescriptor SailLayout SailCommit SailReply SailBacking BuriArm.BuriArmSeq SailFirst.
(* These translation obligations are intentionally not axioms. The data
   section below requires witnesses for the same map and addresses. *)

Definition translations mapping rs :=
  let s := push_state rs in let t := store_state rs in let r := pop_state rs in
  pair_supply mapping s (down (sp s)) MemOp_STORE /\
  supplied mapping t (dest t) MemOp_STORE /\
  pair_supply mapping r (sp r) MemOp_LOAD.

Lemma backed_request mapping rs p d :
  descriptor_ok MemOp_STORE d -> supplied mapping rs p MemOp_STORE ->
  backed mapping (uint p).
Proof.
  intros D S. destruct (S d D) as (a&_&(_&_&_&C)&_).
  unfold backed. pose proof C as (_&_&_&InWord&_).
  specialize (InWord 0 ltac:(lia)). rewrite !Z.add_0_r in InWord.
  now rewrite InWord.
Qed.

Lemma assigned l mapping rs :
  locations l rs -> descriptors rs -> translations mapping rs -> report_map mapping l.
Proof.
  intros (S&_&_&_&P&_&Lo&Hi) (W&_) ((A&B)&C&_).
  destruct (reads_progress _ _ _ _ (W (register_lookup R1 rs))) as (d&_&D&_).
  pose proof (backed_request _ _ _ _ D A) as R1.
  pose proof (backed_request _ _ _ _ D B) as R2.
  pose proof (backed_request _ _ _ _ D C) as R3.
  rewrite S,Lo in R1. rewrite S,Hi in R2. rewrite P in R3. split; [exact R1|now split].
Qed.

Lemma exec_site l mapping rs init code :
  stage (site_request rs) init code (cons (Name SEE) nil) ->
  site_contract l mapping rs -> supplied mapping rs (dest rs) MemOp_STORE ->
  sexec init code rs tt.
Proof.
  intros Prefix W S. eapply stage_run;[exact Prefix|].
  intros t m (->&d&D&->). exact (site_runs _ _ _ _ W S D).
Qed.

(* Apply the proved decoder equations through their stage judgments.
   Expanding the full decoder again makes conversion prohibitively slow. *)
Local Opaque site_mark mark_pair target reload_state __DecodeA64.

Definition decoded rs :=
  let s := push_state rs in let t := site_mark (target rs) in let r := mark_pair 609 (reload_state rs) in
  sexec (reset rs) (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (register_set SP_EL0 (down (sp s)) s) tt /\
  sexec (reset (target rs)) (__DecodeA64 (uint (register_lookup _PC (target rs))) (at_setter 1)) t tt /\
  sexec (reset (reload_state rs)) (__DecodeA64 (uint (register_lookup _PC (reload_state rs))) (at_body 12))
    (popped r (register_lookup R1 s) (register_lookup R30 s)) tt.

Theorem instructions l x y mapping rs ram :
  valid l x y -> locations l rs -> three_requests l rs ->
  contracts l mapping rs -> translations mapping rs -> report_map mapping l ->
  let after := view mapping (updated mapping l ram) in
  decoded rs /\ load 8 after slot = Image.message /\
  (forall q, after q = reporter_bytes l (view mapping ram) q).
Proof.
  intros L (_&B&X&Y&_&_&Lo&Hi) (_&_&_&_&Push&(_&_&_&_&Site)&_&_&Pop)
    (Save&Write&Reload) (S&T&R) M after.
  destruct (restored_words _ _ _ _ ram L M) as (U&V&Ptr&_).
  split; [|split;[exact Ptr|exact (updated_view _ _ ram M)]].
  unfold decoded. cbv zeta. unfold store_state,pop_state,push_state in *.
  split.
  - eapply stage_run;[exact Push|].
    intros t m (->&d&D&->). exact (save_runs _ _ _ _ Save S D).
  - split.
    + exact (exec_site _ _ _ _ _ Site Write T).
    + eapply stage_run;[exact Pop|]. intros t m (->&d&D&->).
      eapply load_runs with (ram:=updated mapping l ram);[exact Reload|exact R|exact D| |].
      * rewrite B,Lo,X. exact U.
      * rewrite B,Hi,Y. exact V.
Qed.
Print Assumptions backed_request.
Print Assumptions assigned.
Print Assumptions exec_site.
Print Assumptions instructions.
