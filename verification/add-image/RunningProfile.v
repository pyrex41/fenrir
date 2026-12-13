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
Require Import RunningFields.
Require Import RunningCheck.
From stdpp.bitvector Require Import definitions tactics.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.
Import SailReadOnly.

Lemma not32 rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun b => b = false) (ELUsingAArch32 EL1).
Proof. fields_tree. reflexivity. Qed.

Lemma generation rs : route_ready rs -> running_fields rs ->
  reads rs (fun _ => True) (AArch64_GenerateDebugExceptions tt).
Proof.
  intros (U&L&T&_) A.
  pose proof A as (_&_&_&OS&MD&_).
  pose proof U as (_&_&_&_&_&_&EL&_).
  pose proof T as (SEL&_).
  unfold AArch64_GenerateDebugExceptions.
  eapply reads_bind;[exact (current_label _ U L T)|]. intros ss ->.
  apply Lookup. apply Lookup. rewrite EL.
  unfold AArch64_GenerateDebugExceptionsFrom,or_boolM.
  eapply reads_bind with (P:=fun b => b = false).
  { eapply reads_bind with (P:=fun b => b = false).
    { eapply reads_bind with (P:=fun b => b = false).
      { apply Lookup. rewrite OS. apply Returns. reflexivity. }
      intros b ->. exact (no_lock _ A). }
    intros b ->. exact (running_status _ A). }
  intros b ->. eapply reads_bind with (P:=fun b => b = false).
  { unfold and_boolM. eapply reads_bind with (P:=fun b => b = false).
    { change (reads rs (fun b => b = false) (IsSecureEL2Enabled tt)). unfold IsSecureEL2Enabled. eapply reads_bind with (P:=fun b => b = false).
      { apply Lookup. rewrite SEL. apply Returns. reflexivity. }
      intros b ->. apply Returns. reflexivity. }
    intros b ->. apply Returns. reflexivity. }
  intros b ->. discard_field.
  eapply reads_bind with (P:=fun _ => True).
  { apply Lookup. rewrite MD. eapply reads_bind;[exact (not32 _ U L T)|].
    intros c ->. apply Returns. exact I. }
  intros c _. apply Returns. exact I.
Qed.

Lemma running_profile rs : route_ready rs -> running_fields rs -> clean_profile rs.
Proof.
  intros R A. exists (fun _ => True),(fun b => b = false).
  split;[exact (generation _ R A)|]. split;[exact (no_halt _ R A)|].
  intros g h _ ->. left. split;[|reflexivity].
  destruct A as (_&_&M&_). unfold enabled_bit. rewrite M. reflexivity.
Qed.
Print Assumptions running_profile.
