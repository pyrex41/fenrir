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

Lemma stage_witness A rs P (m:Mon A) ws (Q:regstate -> A -> Prop) :
  stage P rs m ws ->
  (forall state rest,P state rest -> exists s v, sexec state rest s v /\ Q s v) ->
  exists s v, sexec rs m s v /\ Q s v.
Proof.
  intros H K. induction H as [rs m E|rs T r ak k ws S [s [a [E V]]]|
                          rs T r ak v k ws S [s [a [E V]]]|rs ty k ws [v V] All IH].
  - now apply K.
  - exists s,a. split;[now apply SRead|exact V].
  - exists s,a. split;[now apply SWrite|exact V].
  - destruct (IH v V) as (s&a&E&B). exists s,a. split;[eapply SChoose;exact E|exact B].
Qed.

Definition identity_ok (p:mword 64) :=
  let pa : mword 56 := subrange_vec_dec p 55 0 in
  eq_vec (subrange_vec_dec pa (Z.sub (length_mword pa) 1) 16)
    (ZeroExtend1 (Z.add (Z.sub (Z.sub 56 1) 16) 1) UART_BASE) = false /\
  covers (fun q => q) (uint p) (uint pa).

Lemma covers_self v a :
  v = a -> 0 <= a -> a+8 <= 2^56 -> a mod 8 = 0 -> covers (fun q => q) v a.
Proof.
  intros -> L H A. unfold covers. repeat split; auto.
Qed.

Lemma sample_identity x y :
  let p := down (frame (sample_layout x y)) in
  identity_ok (low_at p) /\ identity_ok (high_at p).
Proof.
  split; unfold identity_ok; split; try apply covers_self; vm_compute;
    first [reflexivity | discriminate].
Qed.

Lemma checked_witness rs p d :
  walk_ready rs p d -> identity_ok p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 8) ->
  translates_to (fun q => q) rs p d (clear_guard rs).
Proof.
  intros W (Ord&Cover) Debug.
  destruct (stage_witness _ _ _ _ _ (fun s a => s = clear_guard rs /\ good_address p a)
    (translate_checked _ _ _ W Debug)) as (s&a&E&->&No&V&P).
  - intros t rest (->&a&A&->). exists (clear_guard rs),a. split;[apply SRet|now split].
  - exists a. split;[exact E|]. split;[exact No|]. split;[exact V|].
    unfold ordinary_ram. rewrite P. now split.
Qed.
Print Assumptions sample_identity.
Print Assumptions checked_witness.
