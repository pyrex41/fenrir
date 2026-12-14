(* The return loads the saved link from the actual post-output RAM. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import Link SailGuarded SailOpening SailRetry SailReporter SailStackRequests SailWordStep
  CallerStage CallerRead CallerDecode RuntimeReturn DecimalWords DecimalRuntimeReturn
  DecimalReturnStatus DecimalQuietScratch DecimalExitProjection DecimalQuietWrapper
  DecimalMust DecimalReplies.
Import Defs.
Open Scope Z.

Definition exit_run_from rs ram last out :=
  exists z loaded u,
    sexec rs (write_reg __BranchTaken false) z tt /\
    answered (reset z) ram
      (__DecodeA64 (uint (register_lookup _PC z)) (decimal_word 55)) loaded out tt /\
    increment loaded u /\ runtime_return u last.

Definition exit_seen code last :=
  status_is code last /\ observe_exit (exit_projection last) =
    Some (0x1029c4,94,uint code,-48,true).

Lemma load_and_return code ram rs z :
  quiet_wrapper code ram rs ->
  sexec rs (write_reg __BranchTaken false) z tt ->
  must (__DecodeA64 (uint (register_lookup _PC z)) (decimal_word 55)) (reset z) ram
    (fun loaded out _ =>
      out = ram /\ (exists u, increment loaded u) /\
      forall u, increment loaded u ->
        (exists last, runtime_return u last) /\
        forall last, runtime_return u last -> exit_seen code last).
Proof.
  intros (_&_&All) Z. destruct (All z Z) as (Read&_).
  eapply must_stage;[exact Read|].
  intros s m (((_&d&G&Eq)&Load)&Returns).
  eapply must_load;[exact (Load d G Eq)|]. exact (conj eq_refl Returns).
Qed.

Theorem answered_exit code ram rs :
  quiet_wrapper code ram rs ->
  (exists last out, exit_run_from rs ram last out) /\
  forall last out, exit_run_from rs ram last out -> out = ram /\ exit_seen code last.
Proof.
  intro H. split.
  - destruct (proj1 (proj2 H)) as (z&Z).
    destruct (answered_all _ _ _ _ _ (load_and_return _ _ _ _ H Z))
      as ((s&out&[]&R)&All).
    destruct (All s out tt R) as (_&(u&U)&K).
    destruct (proj1 (K u U)) as (last&L).
    exists last,out,z,s,u. exact (conj Z (conj R (conj U L))).
  - intros last out (z&s&u&Z&R&U&L).
    destruct (proj2 (answered_all _ _ _ _ _ (load_and_return _ _ _ _ H Z)) s out tt R)
      as (Eq&_&K).
    exact (conj Eq (proj2 (K u U) last L)).
Qed.
Print Assumptions answered_exit.
