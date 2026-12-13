(* One joint theorem with an explicit abstraction boundary at each transfer.
   The machine relation begins at the constructed entry, never at guest boot. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Program Exit Process FrameBytes.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 SailJoin SailInvoke SailExclusive SailProgram
  SailReporter.
Import Defs.
Open Scope Z.

Definition call_with_summaries save reload m rs rc out last :=
  exists boundary, machine rs rc boundary /\
    ((rc = 0 /\ out = m /\ last = boundary) \/
     (rc = 1 /\ summarized save reload m boundary out last)).

Definition result_of l x y m status cell out last :=
  register_lookup _PC last = Ox"0000000000102A48" /\
  register_lookup R30 last = Ox"0000000000102A48" /\
  register_lookup SP_EL0 last = frame l /\
  uint (register_lookup R1 last) = status /\
  load 8 out slot = cell /\
  ((status = 0 /\ sint (register_lookup R0 last) = x+y /\ out = m) \/
   (status = 1 /\ uint (register_lookup R0 last) = message /\ out = reporter_bytes l m)).

Definition refines_call l x y m status cell :=
  forall save reload,
  let rs := invoke (SailJoin.word x) (SailJoin.word y) (frame l) in
  let runs := call_with_summaries save reload m rs in
  (exists out last, runs status out last) /\
  forall rc out last, runs rc out last ->
    rc = status /\ result_of l x y m status cell out last.

Lemma call_both l x y m status cell :
  valid l x y -> I64 x -> I64 y -> fragments l x y status ->
  ((~I64 (x+y) /\ status = 1 /\ cell = message) \/
   (I64 (x+y) /\ status = 0 /\ cell = load 8 m slot)) ->
  refines_call l x y m status cell.
Proof.
  intros L X Y (_&_&_&_&_&_&(SomePath&All)) Verdict save reload rs runs.
  destruct (flag_correct x y X Y) as (Flag&_).
  split.
  - destruct SomePath as (z&A). destruct A as [(Z&B)|(Z&B)].
    + exists m,z,z. split; [left;auto|left;auto].
    + assert (O:overflow_bit x y = true) by (apply Flag;destruct Verdict as [(Bad&_)|(_&Q&_)];[exact Bad|lia]).
      destruct (reporter_result _ _ _ m save reload z L X Y O B) as ((out&last&T)&_).
      exists out,last,z. split;right;auto.
  - intros rc out last (z&A&T).
    destruct (All _ _ A) as (R&S&Link&Cases).
    split; [exact R|]. subst status.
    destruct T as [(->&->&->)|(->&U)].
    + destruct Cases as [(_&P&V&Sum)|(W&_)]; [|discriminate].
      destruct Verdict as [(_&W&_)|(_&_&Cell)]; [discriminate|].
      unfold result_of. rewrite P,Link,S,V,Cell,(embed _ X) in *.
      rewrite (embed _ Y) in Sum. repeat split;try reflexivity. left. auto.
    + destruct Cases as [(W&_)|(_&_&V&_)]; [discriminate|].
      destruct Verdict as [(Bad&_&Cell)|(_&W&_)]; [|discriminate].
      destruct A as [(W&_)|(_&B)]; [discriminate|].
      destruct (proj2 (reporter_result _ _ _ m save reload z L X Y (proj2 Flag Bad) B) _ _ U)
        as (->&P&LR&Status&Stack&Addr).
      unfold sp in Stack.
      destruct (report_frame _ _ _ m L) as (_&_&_&_&_&Read&_).
      unfold result_of. rewrite LR,Link,Stack,S,Status,V,Cell,Read.
      repeat split;try reflexivity;try assumption. right. auto.
Qed.
Print Assumptions call_both.

Theorem source_and_both_paths P W respond tick (w:W) x y l write flags scratch (m:memory) :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    registers (input l) = Some (y,x) /\
    fragments l x y status /\
    refines_call l x y m status cell /\
    application write l flags scratch (load 8 m slot) = Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = load 8 m slot)).
Proof.
  intros S X Y L F.
  destruct (source_and_fragments P W respond tick w x y l write flags scratch
    (load 8 m slot) S X Y L F) as
    (a&b&c&n&v&lev&rc&out&cell&A&B&Init&Eval&Cmd&Reg&Arm&App&Final&Verdict).
  exists a,b,c,n,v,lev,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|]. split; [exact Eval|].
  split; [exact Cmd|]. split; [exact Reg|]. split; [exact Arm|]. split.
  - apply (call_both _ _ _ _ _ _ L X Y Arm).
    destruct Verdict as [(Bad&_&R&_&C)|(Good&_&R&_&C)]; [left|right];auto.
  - split; [exact App|]. split; [exact Final|exact Verdict].
Qed.
Print Assumptions source_and_both_paths.
