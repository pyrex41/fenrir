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
Require Import PlainSave ReachedPair.
Theorem decoded_sample x y ram :
  I64 x -> I64 y -> overflow_bit x y = true ->
  let l := sample_layout x y in let mapping := (fun q : Z => q) in
  let path := overflow_prefix (candidate l x y) in
  (exists rs,path rs) /\ forall rs, path rs ->
    let t := mark_pair 616 rs in let u := clear_guard t in
    fetched rs (at_body 8) /\
    sexec (reset rs) (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8))
      (register_set SP_EL0 (down (sp t)) u) tt /\
    (forall d, plain_gpr MemOp_STORE d ->
      linked_steps l mapping t ram d u u (saved_ram mapping t ram)).
Proof.
  intros X Y O l mapping path.
  destruct (reached_pair x y ram X Y O) as (A&K).
  split;[exact A|]. intros rs T t u.
  destruct (two_views x y) as (L&_). fold l in L.
  destruct (candidate_entry l _ _ X Y O) as (H&V&S&P&M).
  destruct (generic_report _ H V) as (_&B).
  destruct (B _ T) as (PC&E&D&Enc&One&Link). rewrite S in E.
  destruct (path_profile _ _ _ H V P T) as (_&_&Label&C&I).
  destruct (preserved _ _ H V T) as (SP&_).
  assert (SetUp:setup rs) by (split; [exact SP|now split]).
  destruct (stack_checks _ _ _ L) as (Align&_&_&First&_).
  assert (Decode:routed_plain_save rs).
  { apply decoded_plain; [|now rewrite E]. split; [exact D|].
    split;[exact SetUp|]. split; [exact Label|now rewrite E]. }
  split; [unfold fetched;rewrite PC;vm_compute;reflexivity|].
  split;[|intros d G; exact (proj1 (K rs T d G))].
  eapply stage_run;[exact Decode|].
  intros s rest (->&d&G&->). exact (proj2 (K rs T d G)).
Qed.
Print Assumptions decoded_sample.
