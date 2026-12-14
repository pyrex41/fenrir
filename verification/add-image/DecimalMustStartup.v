Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import SailStep SailOpening SailRetry SailReporter SailStage SailStackRequests SailWordStep
  SailGuarded SiteWalk EntryWrite EntryDecode InputRead InputFinish InputDecode
  DecimalWords DecimalEntryCall DecimalEntryPath DecimalEntryParser
  DecimalInputAdvance DecimalInputPath.
Import Defs.
Open Scope Z.
Require Import DecimalStartup DecimalMust EntryMemory.

Definition must_input ram (post : regstate -> Prop) u :=
  (exists z, sexec u (write_reg __BranchTaken false) z tt) /\
  forall z, sexec u (write_reg __BranchTaken false) z tt ->
    must (__DecodeA64 (uint (register_lookup _PC u)) (decimal_word 1))
      (reset z) ram (fun loaded out _ =>
        out = ram /\ (exists q, increment loaded q) /\
        forall q, increment loaded q -> command_ready q /\ post q).

Definition must_startup ram post rs :=
  (exists t, call_wrapper rs t) /\
  forall t, call_wrapper rs t ->
    wrapper_entry t /\ (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
    forall z, sexec t (write_reg __BranchTaken false) z tt ->
      must (__DecodeA64 (uint (register_lookup _PC t)) (decimal_word 0))
        (reset z) ram (fun saved out _ =>
          out = link_ram ram /\ (exists u, increment saved u) /\
          forall u, increment saved u -> parser_ready u /\ must_input out post u).

Theorem startup_must x y ram post rs :
  startup_path x y ram post rs -> must_startup ram post rs.
Proof.
  intros (Call&All). split;[exact Call|]. intros t T.
  destruct (All t T) as (Entry&Clear&Save).
  split;[exact Entry|]. split;[exact Clear|]. intros z Z.
  eapply must_stage;[exact (Save z Z)|].
  intros s m ((_&d&_&_&Store)&(Next&Parser)&Read).
  eapply must_store;[exact Store|]. split;[reflexivity|]. split;[exact Next|].
  intros u U. split;[exact (Parser u U)|].
  destruct (Read u U) as (Begin&Load). split;[exact Begin|]. intros v V.
  eapply must_stage;[exact (Load v V)|].
  intros r rest ((_&desc&_&_&Fetch)&(Advance&Cmd)&K).
  eapply must_load;[exact Fetch|]. split;[reflexivity|]. split;[exact Advance|].
  intros q Q. exact (conj (Cmd q Q) (K q Q)).
Qed.
Print Assumptions startup_must.
