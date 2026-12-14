Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import SailStep SailOpening SailRetry SailReporter SailStage SailStackRequests SailWordStep
  SailGuarded SiteWalk EntryWrite EntryDecode InputRead InputFinish InputDecode
  DecimalWords DecimalEntryCall DecimalEntryPath DecimalEntryParser
  DecimalInputAdvance DecimalInputPath.
Import Defs.
Open Scope Z.
Require Import DecimalStartup DecimalMust EntryMemory.
Require Import DecimalMustStartup DecimalReplies DecimalRamPaths DecimalPaths
  DecimalEndPath Segment EntryMemory.

Definition decoded n rs ram t out :=
  exists z, sexec rs (write_reg __BranchTaken false) z tt /\
    answered (reset z) ram
      (__DecodeA64 (uint (register_lookup _PC rs)) (decimal_word n)) t out tt.

Definition startup_run rs ram q out :=
  exists t saved bytes u loaded,
    call_wrapper rs t /\ decoded 0 t ram saved bytes /\ increment saved u /\
    decoded 1 u bytes loaded out /\ increment loaded q.

Theorem startup_runs rs ram post :
  must_startup ram post rs ->
  (exists q out, startup_run rs ram q out) /\
  forall q out, startup_run rs ram q out ->
    out = link_ram ram /\ command_ready q /\ post q.
Proof.
  intros (Call&All). split.
  - destruct Call as (t&T).
    destruct (All t T) as (_&(z&Z)&Save).
    destruct (answered_all _ _ _ _ _ (Save z Z)) as ((s&bytes&[]&S)&Every).
    destruct (Every s bytes tt S) as (_&(u&U)&Next).
    destruct (Next u U) as (_&(v&V)&Read).
    destruct (answered_all _ _ _ _ _ (Read v V)) as ((r&out&[]&R)&Each).
    destruct (Each r out tt R) as (_&(q&Q)&_).
    exists q,out,t,s,bytes,u,r. split;[exact T|].
    split;[exists z;auto|]. split;[exact U|]. split;[exists v;auto|exact Q].
  - intros q out (t&s&bytes&u&r&T&(z&Z&S)&U&(v&V&R)&Q).
    destruct (All t T) as (_&_&Save).
    destruct (proj2 (answered_all _ _ _ _ _ (Save z Z)) s bytes tt S)
      as (Eq&_&Next).
    destruct (Next u U) as (_&_&Read).
    destruct (proj2 (answered_all _ _ _ _ _ (Read v V)) r out tt R)
      as (Same&_&End).
    exact (conj (eq_trans Same Eq) (End q Q)).
Qed.
Print Assumptions startup_runs.

Require Import Link CheckedAdd DecimalClassified DecimalPrepared WrapperSeed.
Require DecimalApplication.
Theorem prepared_runs x y ram write {initial : regstate} :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram initial ->
  (exists q out, startup_run initial ram q out) /\
  forall q out, startup_run initial ram q out ->
    out = link_ram ram /\ command_ready q /\
    progresses regstate (parse_checked out)
      (ram_call write x y ram (pair_status x y) (pair_chunks x y)) q.
Proof.
  intros X Y W Ready.
  destruct (classified_paths x y ram initial write X Y W Ready) as (Paths&_).
  destruct (startup_runs _ _ _ (wrapper_ram_paths _ _ _ _ _ _ _ X Y Paths))
    as (Run&All).
  split;[exact Run|]. intros q out Q.
  destruct (All q out Q) as (->&Cmd&Rest).
  exact (conj eq_refl (conj Cmd Rest)).
Qed.
(* Assumptions reported together in DecimalMatchedPaths. *)
