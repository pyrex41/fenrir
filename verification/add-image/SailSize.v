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

(* Both possible address tops in the model must accept both sample words. *)
Lemma sample_size x y tbid kind tbi :
  let p := down (frame (sample_layout x y)) in
  let top := AArch64_AddrTop tbid kind tbi in
  is_zero_subrange (low_at p) top 56 = true /\
  is_zero_subrange (high_at p) top 56 = true.
Proof.
  unfold AArch64_AddrTop.
  repeat match goal with |- context [if ?b then _ else _] => destruct b end;
    split; vm_compute;reflexivity.
Qed.

Example size_boundary :
  is_zero_subrange (Ox"00FFFFFFFFFFFFFF") 63 56 = true /\
  is_zero_subrange (Ox"0100000000000000") 63 56 = false.
Proof. vm_compute. auto. Qed.
Print Assumptions sample_size.
Print Assumptions size_boundary.
