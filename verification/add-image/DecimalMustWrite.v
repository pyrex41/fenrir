Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import DecimalWords DecimalStore DecimalIssue DecimalReply DecimalByte
  DecimalFrame FrameBytes SailStage SailStackRequests SailParameters
  SiteWalk SiteReady ResultStore OutputRun ByteWrite.

Require Import DecimalWrite DecimalTotal StoreReturn SailFields ByteReply ScanReply SailAlignmentCheck.
Require Import DecimalWriteAll DecimalMust DecimalRuns.

Lemma store_octet ram (r:Interface.WriteReq.t 1%N) :
  store (N.to_nat 1%N) ram (uint (Interface.WriteReq.pa r : mword 56))
    (bv_unsigned (Interface.WriteReq.value r)) = apply_write r ram.
Proof.
  change (replace_byte ram (uint (Interface.WriteReq.pa r : mword 56))
    (bv_unsigned (Interface.WriteReq.value r) mod 256) = apply_write r ram).
  rewrite Z.mod_small;[reflexivity|].
  exact (bv_unsigned_in_range 8 (Interface.WriteReq.value r)).
Qed.

Lemma completes_must A last out x rs ram (m:Mon A) ws bs
    (post:regstate -> memory -> A -> Prop) :
  completes last out x rs ram m ws bs -> post last out x -> must m rs ram post.
Proof.
  intros Run End. induction Run;cbn [must response].
  - exact End.
  - assumption.
  - assumption.
  - split;assumption.
  - rewrite store_octet. assumption.
Qed.

Theorem formatter_write rs ram pc i :
  ready_at rs -> (i < 64)%nat ->
  uint (previous_byte rs) = result_base + Z.of_nat i ->
  let op := __DecodeA64 pc (decimal_word 30) in
  (exists t out v, ram_run (reset rs) ram op t out v) /\
  forall t out v, ram_run (reset rs) ram op t out v ->
    t = stored_state rs /\ out = update_byte ram rs.
Proof.
  intros R L A op.
  assert (M:must op (reset rs) ram
    (fun t out _ => t = stored_state rs /\ out = update_byte ram rs)).
  { eapply completes_must;[exact (write_all rs ram pc i R L A)|]. split;reflexivity. }
  split;[eapply must_inhabited;exact M|]. intros t out v Run.
  exact (must_all _ _ _ _ _ _ _ _ Run M).
Qed.
Print Assumptions formatter_write.
