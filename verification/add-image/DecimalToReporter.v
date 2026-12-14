(* Connect both dispatch branches to the mathematical checked sum. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import Link CheckedAdd AddFlag DecimalDigits FrameBytes CallerRead SailReporter
  RuntimeReturn ResultFrame Segment SegmentBind SiteReady SiteWalk ClearValue
  DecimalCursor DecimalCount DecimalLoop DecimalInduction DecimalSelect DecimalEntry
  DecimalFormatted DecimalReturn DecimalObserve DecimalReleaseSteps DecimalReleasePath
  DecimalQuietWrapper.
Require DecimalApplication.

Require Import SailSite DecimalDispatch DecimalSuccess.

Open Scope Z.

Require Import DecimalSuccessDispatch DecimalOverflow DecimalStrings DecimalFailureDispatch.
Require DecimalImage DecimalLoaded DecimalGraduation.

Require Import SailDecode SailHandler SailCycle SailGuarded SailCheckMark SailBranch
  SuccessReady ParsedReady DecimalBodyTarget DecimalBodyBranch DecimalBodyInvoke DecimalOutcome.
Require Import DecimalInRange DecimalAddCall DecimalWords DecimalFetch DecimalWrapper
  SailWitness RunningFields SailProfile.

Require Import DecimalCallEntry DecimalBodyRoute DecimalRestore.

Definition report_start t :=
  ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
  register_lookup _PC t = Ox"0000000000102B10" /\
  sp t = caller_slot /\
  register_lookup R1 t = Ox"0000000000000001" /\
  register_lookup R30 t = Ox"0000000000102A48" /\
  decimal_fetch t (at_body 8).

Theorem overflow_from_call x y rs :
  I64 x -> I64 y -> ~ I64 (x+y) -> pair_call_ready x y rs ->
  progresses regstate (List.app call_steps (cons overflow_prefix nil)) report_start rs.
Proof.
  intros X Y Bad H.
  pose proof (proj2 (proj1 (flag_correct x y X Y)) Bad) as Flag.
  eapply segment_bind;[exact (pair_call x y rs H)|].
  intros t (Ready&Entry&Stack&A&B).
  assert (O:over t) by (unfold over;now rewrite A,B).
  destruct (at_restore _ Entry O) as (SP&U&P&E&Saved&Link).
  destruct (route_result _ SP U P E) as ([last Run]&All).
  split.
  - exists last,(selected t). split;[apply (loaded_prefix _ _ Entry);reflexivity|exact Run].
  - intros z (mid&Open&Path). apply (loaded_prefix _ _ Entry) in Open. subst mid.
    specialize (All z Path). unfold sp in Stack. rewrite Saved,Link,Stack in All.
    unfold report_start. split;[|split;[|exact All]].
    + apply (route_iff _ _ SP U P E) in Path. subst z.
      pose proof (selected_ready _ Ready) as Mid.
      unfold before_push,redirect,at_report,fail_code,back,pc_next,restored,marked,reset,clear_branch.
      preserve_ready. exact Mid.
    + apply (route_iff _ _ SP U P E) in Path. subst z.
      unfold before_push,redirect,at_report,fail_code,back,pc_next,restored,marked,reset,clear_branch.
      simplify_regs. exact E.
Qed.
Print Assumptions overflow_from_call.
