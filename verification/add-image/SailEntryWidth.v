Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs. Open Scope Z.
Require Import BuriArm.BuriArmSeq SailStackPath SailAccess SailLabels SailGpr SailStackRequests
  SailRegime SailContext SailBeginTranslation SailWidth SailInitWidth SailStage SailDescriptor.
(* Preserve the width field through the actual overflow prefix. Check
   both the old state and a new candidate. Neither stands for boot. *)
Definition profile n rs :=
  translation_fields rs /\ width rs = n /\ labels rs /\ fixed_fields rs /\
  register_lookup SPESampleInFlight rs = false.

Lemma path_profile n rs last :
  entry_state rs -> over rs -> profile n rs -> overflow_prefix rs last -> profile n last.
Proof.
  intros H O (F&W&L&C&S) T.
  destruct (preserved _ _ H O T) as (_&K&E).
  pose proof (labels_preserved _ _ H L O T) as B.
  assert (Q:translation_fields last /\ width last = n).
  { destruct T as (mid&A&R). apply (loaded_prefix _ _ H) in A. subst mid.
    destruct (at_restore _ H O) as (SP&U&P&Enc&_).
    apply (route_iff _ _ SP U P Enc) in R. subst last.
    unfold translation_fields,width,before_push,redirect,at_report,fail_code,back,
      pc_next,restored,marked,reset,clear_branch. simplify_regs.
    unfold selected,after_dir. destruct (ov _);
      unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
      simplify_regs;split;assumption. }
  destruct Q as (V&N). split; [exact V|]. split;[exact N|].
  split;[exact B|]. split;[now apply K|now rewrite E].
Qed.

Definition checks n rs :=
  route_ready rs /\ width rs = n /\
  reads rs (fun b => b = false) (AArch64_S1Enabled Regime_EL10 AccessType_GPR) /\
  reads rs (fun b => b = false) (EL2Enabled tt) /\
  forall p d, AccessDescriptor_el d = EL0 ->
    stage (fun t m => t = rs /\ at_full p d m) rs
      (AArch64_TranslateAddress p d true 8) nil.

Lemma checks_at_save n rs :
  profile n rs -> user_branch rs -> checks n (mark_pair 616 rs).
Proof.
  intros (F&W&L&_&I) U.
  assert (R:route_ready (mark_pair 616 rs)).
  { unfold route_ready,user_branch,labels,translation_fields,mark_pair,reset.
    simplify_regs. split; [exact U|]. split; [exact L|now split]. }
  split; [exact R|]. split.
  - unfold width,mark_pair,reset. simplify_regs. exact W.
  - split;[destruct R as (A&B&C&_);exact (first_disabled _ A B C)|].
    split; [destruct R as (A&B&C&_);exact (no_second_stage _ A B C)|].
    intros p d E. exact (lead_in _ _ _ R E).
Qed.

Definition reaches_save n rs :=
  (exists last, overflow_prefix rs last) /\
  forall last, overflow_prefix rs last -> saving last /\ checks n (mark_pair 616 last).

Lemma to_save l x y n rs :
  valid l x y -> entry_state rs -> over rs -> sp rs = frame l -> profile n rs ->
  reaches_save n rs.
Proof.
  intros L H O S P.
  destruct (generic_report _ H O) as (Run&All). split; [exact Run|].
  intros last A. destruct (All _ A) as (_&E&D&_). rewrite S in E.
  pose proof (path_profile n _ _ H O P A) as F.
  split; [|exact (checks_at_save _ _ F (proj1 D))].
  destruct (stack_checks _ _ _ L) as (T&_&_&G&_).
  apply decoded_save;[|now rewrite E].
  destruct (preserved _ _ H O A) as (Stack&_).
  destruct F as (_&_&Labels&C&I).
  split;[exact D|]. split;[split;[exact Stack|now split]|].
  split;[exact Labels|now rewrite E].
Qed.
Print Assumptions path_profile.
Print Assumptions checks_at_save.
Print Assumptions to_save.
