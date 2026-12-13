Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailCall SailTarget SailNext SailRetry SailOpening SailFetch
 SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite.
Import Defs.
Open Scope Z.

Theorem report_config a b sp last :
  AddFlag.overflow_bit (sint a) (sint b) = true ->
  overflow_prefix (invoke a b sp) last ->
  direct last /\ register_lookup __ThisInstrEnc last = __A64.
Proof.
  intros V (mid&A&B). destruct (entry_possible a b sp) as (H&X&Y&S).
  apply (loaded_prefix _ _ H) in A. subst mid.
  assert (O:over (invoke a b sp)) by (unfold over;now rewrite X,Y).
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  assert (G:vec_access_dec (register_lookup FeatureImpl (selected (invoke a b sp)))
                         (num_of_Feature FEAT_GCS) = false).
  { unfold selected,after_dir. destruct (ov _);
      unfold before_dir,pc_next,final_regs,taken,next,snapped,reset;simplify_regs;
      destruct H as (_&(_&G&_)&_);exact G. }
  unfold direct,user_branch,before_push,redirect,at_report,fail_code,back,
    pc_next,restored,marked,reset,clear_branch. simplify_regs.
  split; [split;assumption|exact E].
Qed.
Print Assumptions report_config.
