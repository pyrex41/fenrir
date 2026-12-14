(* Every command state produced by the saved-link and pointer-read stages
   is passed to the continuation, with the same RAM and register identities. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import SailStep SailOpening SailRetry SailReporter SailStage SailStackRequests SailWordStep
  SailGuarded SiteWalk EntryWrite EntryDecode InputRead InputFinish InputDecode
  DecimalWords DecimalEntryCall DecimalEntryPath DecimalEntryParser
  DecimalInputAdvance DecimalInputPath.
Import Defs.
Open Scope Z.

Definition decimal_startup_contract ram rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = Ox"0000000000140000" /\
  register_lookup _PC rs = Ox"00000000001000EC" /\
  register_lookup R0 rs = Ox"0000000000108000" /\ points_to_input ram.

Definition continue_input ram (post : regstate -> Prop) u :=
  (exists z, sexec u (write_reg __BranchTaken false) z tt) /\
  forall z, sexec u (write_reg __BranchTaken false) z tt ->
    stage (fun s m => command_read ram (mark_pair 630 z) s m /\
      to_command s /\ forall q, increment (input_loaded s) q -> post q)
      (reset z) (__DecodeA64 (uint (register_lookup _PC u)) (decimal_word 1))
      (cons (Name SEE) nil).

Definition startup_path x y ram post rs :=
  (exists t, call_wrapper rs t) /\
  forall t, call_wrapper rs t ->
    wrapper_entry t /\ (exists z, sexec t (write_reg __BranchTaken false) z tt) /\
    forall z, sexec t (write_reg __BranchTaken false) z tt ->
      stage (fun s m => entry_result x y ram (mark_pair 647 z) s m /\
        to_parser s /\ forall u, increment (link_saved s) u ->
          continue_input (EntryMemory.link_ram ram) post u)
        (reset z) (__DecodeA64 (uint (register_lookup _PC t)) (decimal_word 0))
        (cons (Name SEE) nil).

Theorem decimal_startup_lift x y ram rs (post : regstate -> Prop) :
  decimal_startup_contract ram rs ->
  (forall q, command_ready q -> post q) -> startup_path x y ram post rs.
Proof.
  intros (R&E&S&P&B&Input) K.
  destruct (startup_to_command x y ram rs R E S P B Input) as (Run&All).
  split;[exact Run|]. intros t Call.
  destruct (All t Call) as (Entry&Clear&Save).
  split;[exact Entry|]. split;[exact Clear|]. intros z Z.
  eapply refine_stage;[exact (Save z Z)|]. intros s m (Stored&Next&Read).
  split;[exact Stored|]. split;[exact Next|]. intros u U.
  destruct (Read u U) as (Begin&Load).
  split;[exact Begin|]. intros v V.
  eapply refine_stage;[exact (Load v V)|]. intros r rest (Loaded&Advance).
  split;[exact Loaded|]. split;[exact Advance|]. intros q Q.
  exact (K q (proj2 Advance q Q)).
Qed.
Print Assumptions decimal_startup_lift.
