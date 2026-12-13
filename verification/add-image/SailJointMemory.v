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
Require Import SailExecution SailInputs SailSourceRequests SailBoundaries.
Require Import Call Run Loaded Request SourceData Source Program Exit Process SailExclusive SailPair.

(* For each successful address translation with physical data backed by
   the same RAM, the three instruction runs have the intended result.
   No assertion is made here that translation has such a run. *)
Definition transfers l rs :=
  forall mapping, contracts l mapping rs /\
    (translations mapping rs -> report_map mapping l /\ decoded rs /\
      forall ram, let after := view mapping (updated mapping l ram) in
        load 8 after slot = Image.message /\
        (forall q, after q = reporter_bytes l (view mapping ram) q)).

Lemma all_transfers l x y :
  valid l x y -> I64 x -> I64 y -> requests l x y -> overflow_bit x y = true ->
  forall rs, overflow_prefix (idle (begin_call l x y)) rs -> transfers l rs.
Proof.
  intros L X Y (_&All) O rs T mapping.
  destruct (All rs T) as (D&R).
  pose proof (where_words _ _ _ _ L R) as P.
  pose proof (data_paths _ _ _ _ L (before_data _ _ _ _ X Y O T) R mapping) as H.
  split; [exact H|]. intro S.
  pose proof (assigned _ _ _ P D S) as M.
  split; [exact M|]. split.
  - exact (proj1 (instructions _ _ _ _ _ (fun _ => 0) L P R H S M)).
  - intro ram. exact (proj2 (instructions _ _ _ _ _ ram L P R H S M)).
Qed.

Definition overflow_data l x y mapping ram :=
  requests l x y /\
  forall rs, overflow_prefix (idle (begin_call l x y)) rs ->
    contracts l mapping rs /\
    (translations mapping rs ->
      let after := view mapping (updated mapping l ram) in
      report_map mapping l /\ decoded rs /\ load 8 after slot = Image.message /\
      forall q, after q = reporter_bytes l (view mapping ram) q).

Theorem source_and_memory P W respond tick (w:W) x y l write flags scratch mapping (ram:memory) :
  let m := view mapping ram in
  stack_limit P = None -> I64 x -> I64 y -> valid l x y -> full_write write ->
  exists a b c n v status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    call_input l = Some (begin_call l x y) /\
    refines_call l x y m status cell /\ ready l x y status /\
    application write l flags scratch (load 8 m slot) = Some (0x1000f0,stack l,status,chunks,cell) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message /\ overflow_data l x y mapping ram) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = load 8 m slot)).
Proof.
  intros m S X Y L F.
  destruct (source_and_requests P W respond tick w x y l write flags scratch m S X Y L F)
    as (a&b&c&n&v&rc&out&cell&A&B&Init&Eval&Place&Call&Ready&App&Verdict).
  exists a,b,c,n,v,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|]. split; [exact Eval|].
  split; [exact Place|]. split; [exact Call|]. split; [exact Ready|]. split; [exact App|].
  destruct Verdict as [(Bad&Obs&Code&Chunks&Cell&R)|Good]; [left|now right].
  split; [exact Bad|]. split; [exact Obs|]. split; [exact Code|].
  split; [exact Chunks|]. split; [exact Cell|]. split; [exact R|].
  intros rs T.
  destruct (all_transfers _ _ _ L X Y R (proj2 (proj1 (flag_correct _ _ X Y)) Bad) rs T mapping)
    as (C&K).
  split; [exact C|]. intro Witness.
  destruct (K Witness) as (M&Run&Out).
  split; [exact M|]. split; [exact Run|exact (Out ram)].
Qed.
Print Assumptions all_transfers.
Print Assumptions source_and_memory.

(* Non-vacuous counterexample to assuming all local layouts have an
   identity translation. There is an overflow prefix, but no such
   translation witnesses for it at this layout. *)
Theorem identity_limit x y :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := high_layout x y in
  let path := overflow_prefix (idle (begin_call l x y)) in
  valid l x y /\ (exists rs, path rs) /\
  forall rs, path rs -> ~ translations (fun q => q) rs.
Proof.
  intros X Y O l path.
  destruct (unbacked_layout x y) as (L&Unmapped).
  destruct (reporter_requests _ _ _ L X Y O) as (Run&All).
  split; [exact L|]. split; [exact Run|].
  intros rs T Bad. destruct (All rs T) as (D&R).
  apply Unmapped. exact (assigned _ _ _ (where_words _ _ _ _ L R) D Bad).
Qed.
Print Assumptions identity_limit.
