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
From Coq Require Import Lia.
Definition word_effects (p v:mword 64) :=
  cons (Changed (Name InGuardedPage))
    (cons (Stored p (subrange_vec_dec p 55 0) v) nil).

Lemma total_word l rs ram p d v :
  plain rs -> quiet (clear_guard rs) -> IsAligned__1 p 8 = true ->
  word_ok l (uint p) (uint v) -> walk_ready rs p d -> identity_ok p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 8) ->
  total l (fun q => q) d (clear_guard rs)
    (place (fun q => q) ram (uint p) (uint v)) tt rs ram
    (single_write p d v) (word_effects p v).
Proof.
  intros P Q B W Walk (Ord&Cover) Debug.
  eapply total_stage with (ws:=nil) (suffix:=word_effects p v);
    [exact (write_translation _ _ d v P B)|].
  intros t rest (->&R). destruct R as [k K].
  assert (S:stage (fun s m => s = clear_guard rs /\ exists a, good_address p a /\ m = k a) rs (AArch64_TranslateAddress p d true 8 >>= k) (cons (Name InGuardedPage) nil)).
  { eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil); [exact (translate_checked _ _ _ Walk Debug)|].
    intros s rest (->&a&H&->). apply Stop. split;[reflexivity|]. exists a. now split. }
  eapply total_stage with (ws:=cons (Name InGuardedPage) nil)
    (suffix:=cons (Stored p (subrange_vec_dec p 55 0) v) nil).
  - exact S.
  - intros s m (->&a&(F&V&A)&->).
    eapply total_reaches;[exact (K _ _ Q F)|].
    assert (O:ordinary_ram a) by (unfold ordinary_ram; rewrite A; exact Ord).
    pose proof (proj1 (proj2 (proj2 (proj2 Cover))) 0 ltac:(lia)) as E.
    rewrite !Z.add_0_r in E. unfold place.
    replace (store 8 ram (uint p) (uint v)) with
      (store 8 ram (uint (subrange_vec_dec p 55 0 : mword 56)) (uint v)) by now rewrite <- E.
    exact (total_post _ _ _ _ _ _ _ _ _ _ (deliver_event _ _ _ O) V A W Cover).
Qed.
Print Assumptions total_word.
