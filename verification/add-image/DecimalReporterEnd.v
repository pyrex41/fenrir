(* Connect every reporter return to the arithmetic dispatch interface. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import Link CheckedAdd AddFlag FrameBytes SailBoundaries SailReporter SailOpening
  SailRetry SailStackRequests SailWordStep SailStage SailCall SailTrap SailSpill
  SaveToSite SiteWalk SiteReady SampleReload CallerRead RuntimeReturn Segment
  DecimalStrings DecimalPreserve DecimalMaterialize DecimalSpill DecimalStoreSite
  DecimalHelperReturn DecimalReload DecimalToReporter DecimalOutcome DecimalDispatch.
Require DecimalImage DecimalApplication DecimalLoaded.
Import Defs.
Open Scope Z.

Definition reporter_end x y ram rs (post:regstate -> memory -> Prop) :=
  stage (fun s m =>
    let t := mark_pair 616 rs in
    through_reload (sample_layout x y) ram t s m /\
    forall target, materialize (after_save t) target ->
      forall z, returns_to_load target z ->
        (exists last, finish_report z last) /\
        forall last, finish_report z last ->
          post last (reporter_bytes (sample_layout x y) ram))
    (reset rs) (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8))
    (cons (Name SEE) nil).

Theorem reporter_to_dispatch write x y ram rs :
  I64 x -> I64 y -> ~ I64 (x+y) -> DecimalApplication.full_write write ->
  decimal_strings ram -> load 8 ram (uint caller_slot) = uint runtime_link ->
  report_start rs ->
  reporter_end x y ram rs (fun last out =>
    returned_pair x y last out /\
    progresses regstate (cons dispatch nil)
      (returned_outcome write x y out 1
        (cons DecimalLoaded.prefix (cons DecimalApplication.site nil))) last).
Proof.
  intros X Y Bad W Strings Link Start.
  pose proof (proj2 (proj1 (flag_correct x y X Y)) Bad) as Flag.
  eapply refine_stage;[exact (parsed_reload x y ram rs Start)|].
  intros s m C. split;[exact C|]. intros target U z Z.
  destruct (proj2 (proj1 C) target U) as (Bytes&_&_&Msg&Outside&_&K).
  destruct (K z Z) as (R&_&_&P&E).
  destruct (final_return z R P E) as (Exist&All).
  split;[exact Exist|]. intros last End.
  destruct (All last End) as (Ready&Enc&Addr&LR&One&Frame&_).
  destruct (proj2 C target U z Z) as (_&Restored&_).
  rewrite Bytes in Msg,Outside.
  destruct (decimal_reporter_preserves ram _ (spill (sample_layout x y)) Strings
    ltac:(change (0x108058 + 8 <= 0x13ffe0);lia) Outside) as (Keep&Same).
  assert (Returned:returned_pair x y last (reporter_bytes (sample_layout x y) ram)).
  { unfold returned_pair. rewrite Flag. split;[exact Ready|]. split;[exact Enc|].
    split;[exact Addr|]. split;[rewrite Frame,Restored;reflexivity|].
    split;[exact (eq_trans Same Link)|]. split;[exact One|]. exact (conj Keep Msg). }
  split;[exact Returned|].
  pose proof (decimal_returned_pair write x y last _ X Y W Returned) as Outcome.
  now rewrite Flag in Outcome.
Qed.
Print Assumptions reporter_to_dispatch.
