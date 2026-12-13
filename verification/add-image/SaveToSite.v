(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.
Require Import BuriArm.BuriArmDecode SailCall SailTransfer SailStackPath SailAccess SailLabels SailGpr SailStage SailIssue.
Require Import BuriArm.BuriArmSeq BuriArm.BuriArmAdds SailSingle SailDescriptor SailPrefix.
Require Import SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.
Require Import SailRegime SailWidth SailInitWidth SailEntryWidth SailWidthCase
  SailSaveStage SailArithmetic FrameBytes.
Require Import SailCandidate SailWalkRequest.
Require Import SailWalkSave SailBoundaries SailRam SailParameters SailStageOne SailBlankAddress.
Require Import TagIdentity SailAlignmentCheck.

Require Import SailPosted.
Require Import CheckedOutput.
Require Import TranslateChecked FullAddressProof SampleWalks SailGuardDelta
  SailPostState SailSequential SailBacking.
Require Import CleanCover SamplePair.
Require Import CleanModel.
Require Import RunningFields RunningProfile.
Require Import TotalEffects CheckedWitness.
Require Import TotalWord DerivedPair ReachedPair.
Require Import TotalPair PlainSave.
Require Import TotalSample TraceBytes.
(* Continue at the register file produced by the decoded save. *)
Definition after_save t :=
  pc_next (register_set SP_EL0 (down (sp t)) (clear_guard t)).

Definition location_ready t target :=
  fetched target (at_setter 1) /\
  uint (register_lookup R0 target) = Image.message /\
  uint (add_vec (register_lookup R1 target) (Ox"0000000000000058")) = Image.slot /\
  register_lookup R30 target = Ox"0000000000102B00" /\
  register_lookup SP_EL0 target = down (sp t).

Lemma from_saved_state rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AF0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  let t := mark_pair 616 rs in
  (exists target, materialize (after_save t) target) /\
  forall target, materialize (after_save t) target -> location_ready t target.
Proof.
  intros D P E t.
  assert (U:direct (after_save t)).
  { unfold direct,user_branch,after_save,pc_next,clear_guard,t,mark_pair,reset.
    simplify_regs. exact D. }
  assert (PC:register_lookup _PC (after_save t) = Ox"0000000000102AF4").
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs.
    rewrite P. reflexivity. }
  assert (Enc:register_lookup __ThisInstrEnc (after_save t) = __A64).
  { unfold after_save,pc_next,clear_guard,t,mark_pair,reset. simplify_regs. exact E. }
  destruct (site_address _ U PC Enc) as (A&B). split;[exact A|].
  intros target T. destruct (B _ T) as (_&F&Msg&Slot&Link&SP).
  unfold location_ready. repeat split; try assumption.
  rewrite SP. unfold after_save,pc_next. simplify_regs. reflexivity.
Qed.

Definition save_to_site l ram t s m :=
  accounted l ram t s m /\
  (exists target, materialize (after_save t) target) /\
  forall target, materialize (after_save t) target ->
    location_ready t target /\
    write_site (saved_ram (fun q => q) t ram) target =
      store 8 (saved_ram (fun q => q) t ram) Image.slot Image.message.

Theorem sample_to_site x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    fetched rs (at_body 8) /\
    stage (save_to_site l ram (mark_pair 616 rs)) (reset rs)
      (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Proof.
  intros X Y O l path. destruct (all_sample x y ram X Y O) as (A&B).
  split;[exact A|]. intros rs T. destruct (B rs T) as (F&S).
  destruct (candidate_entry l _ _ X Y O) as (H&V&_).
  destruct (generic_report _ H V) as (_&R).
  destruct (R _ T) as (PC&_&D&E&_).
  destruct (from_saved_state rs D PC E) as (M&N).
  split;[exact F|]. eapply refine_stage;[exact S|]. intros s m W.
  split;[exact W|]. split;[exact M|].
  intros target U. pose proof (N target U) as L. split;[exact L|].
  destruct L as (_&Msg&Slot&_). unfold write_site. now rewrite Msg,Slot.
Qed.
Print Assumptions sample_to_site.
