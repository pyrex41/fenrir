Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import Link CheckedAdd AddFlag FrameBytes SailBoundaries SailReporter SailOpening
  SailRetry SailStackRequests SailWordStep SailStage SailCall SailTrap SailSpill
  SaveToSite SiteWalk SiteReady SampleReload CallerRead RuntimeReturn Segment
  DecimalStrings DecimalPreserve DecimalMaterialize DecimalSpill DecimalStoreSite
  DecimalHelperReturn DecimalReload DecimalToReporter DecimalOutcome DecimalDispatch.
Require DecimalImage DecimalApplication DecimalLoaded.
Require Import DecimalMust DecimalReporterEnd SailParameters SailStore SiteWrite
  DecodedReload TotalSample.
Import Defs.
Open Scope Z.

(* Each decoded instruction consumes the actual RAM of its predecessor.
   The non-memory fragments retain the existing decimal relations. *)
Definition must_report x y ram rs (post : regstate -> memory -> Prop) :=
  must (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8))
    (reset rs) ram (fun saved bytes _ =>
      (exists target, materialize (pc_next saved) target) /\
      forall target, materialize (pc_next saved) target ->
      must (__DecodeA64 (uint (register_lookup _PC target)) (at_setter 1))
        (reset target) bytes (fun stored after _ =>
          pc_next stored = after_location target /\
          after = reporter_bytes (sample_layout x y) ram /\
          (exists z, returns_to_load target z) /\
          forall z, returns_to_load target z ->
          must (__DecodeA64 (uint (register_lookup _PC z)) (at_body 12))
            (reset z) after (fun loaded out _ =>
              loaded = restored_state z /\ out = after /\
              (exists last, finish_report z last) /\
              forall last, finish_report z last -> post last out))).

Theorem reporter_must x y ram rs post :
  reporter_end x y ram rs post -> must_report x y ram rs post.
Proof.
  intros H. unfold must_report. eapply must_stage;[exact H|].
  intros s m (((((Save&Targets&_)&Sites)&Helpers)&Loads)&AndFinish).
  destruct Save as (Eq&d&_&_&Store). subst s.
  eapply must_store;[exact Store|]. split;[exact Targets|].
  intros target T. destruct (Sites target T) as (Site&_).
  destruct (Helpers target T) as (Bytes&_&_&_&_&Returns&_).
  eapply must_stage;[exact Site|].
  intros r rest (Eq&desc&_&_&Write). subst r.
  eapply must_store;[exact Write|]. split;[reflexivity|].
  split;[exact Bytes|]. split;[exact Returns|]. intros z Z.
  destruct (Loads target T z Z) as (Read&_).
  eapply must_stage;[exact Read|]. intros u op (_&rd&_&_&Load).
  eapply must_load;[exact Load|]. split;[reflexivity|]. split;[reflexivity|].
  rewrite Bytes. exact (AndFinish target T z Z).
Qed.
Print Assumptions reporter_must.
