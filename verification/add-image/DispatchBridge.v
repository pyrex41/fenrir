(* A small, reusable composition boundary for the command-line option
   dispatch.  The branch selector is taken from the machine register, so
   this lemma does not predict the branch from a source-level input. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Require Import SailLegal SailReturnPath BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import WrapperSelect SailSite SailCheckMark ScanBranch DispatchWords.

Import Defs.
Open Scope Z.

Definition option_dispatch rs last :=
  dispatch_decide_again (test_byte (register_lookup R0 rs)) rs last.

Lemma option_dispatch_iff rs last :
  user_branch rs ->
  register_lookup _PC rs = Ox"0000000000101E98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (option_dispatch rs last <->
    last = pc_after
      (dispatch_result (test_byte (register_lookup R0 rs))
         (clear_branch rs))).
Proof.
  intros U P E.
  unfold option_dispatch.
  apply dispatch_decide_iff; try assumption.
  reflexivity.
Qed.

Theorem option_dispatch_total rs :
  user_branch rs ->
  register_lookup _PC rs = Ox"0000000000101E98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  exists last, option_dispatch rs last.
Proof.
  intros U P E.
  exists (pc_after
    (dispatch_result (test_byte (register_lookup R0 rs))
      (clear_branch rs))).
  apply (proj2 (option_dispatch_iff rs _ U P E)). reflexivity.
Qed.

Theorem option_dispatch_deterministic rs :
  user_branch rs ->
  register_lookup _PC rs = Ox"0000000000101E98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  forall l1 l2, option_dispatch rs l1 -> option_dispatch rs l2 -> l1 = l2.
Proof.
  intros U P E l1 l2 H1 H2.
  apply (option_dispatch_iff rs l1 U P E) in H1.
  apply (option_dispatch_iff rs l2 U P E) in H2.
  congruence.
Qed.

Print Assumptions option_dispatch_iff.
Print Assumptions option_dispatch_total.
Print Assumptions option_dispatch_deterministic.
