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
Require Import SailBoundaries.

Require Import SailSize.

Definition stable_tag (v : mword 64) :=
  update_subrange_vec_dec v 59 56
    (replicate_bits ((vec_of_bits [access_vec_dec v 55]) : mword 1) 4) = v /\
  update_subrange_vec_dec v 59 56 (Ox"0" : mword 4) = v.

Lemma sample_stable x y :
  let p := down (frame (sample_layout x y)) in
  stable_tag (low_at p) /\ stable_tag (high_at p).
Proof. repeat split; vm_compute; reflexivity. Qed.

Lemma processed_size v tbid kind tbi (tagged unprivileged : bool) :
  stable_tag v ->
  is_zero_subrange v (AArch64_AddrTop tbid kind tbi) 56 = true ->
  let w := if tagged then
    if unprivileged then update_subrange_vec_dec v 59 56
      (replicate_bits ((vec_of_bits [access_vec_dec v 55]) : mword 1) 4)
    else update_subrange_vec_dec v 59 56 (Ox"0" : mword 4)
    else v in
  w = v /\ is_zero_subrange w (AArch64_AddrTop tbid kind tbi) 56 = true.
Proof.
  intros (R&Z) S. destruct tagged, unprivileged; cbv zeta; rewrite ?R, ?Z; auto.
Qed.
Print Assumptions sample_stable.
Print Assumptions processed_size.
