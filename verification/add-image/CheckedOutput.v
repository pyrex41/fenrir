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

Definition good_address p a :=
  IsFault a = false /\ AddressDescriptor_vaddress a = p /\
  physical a = subrange_vec_dec p 55 0.

Lemma created rs p oa attrs :
  FullAddress_address oa = subrange_vec_dec p 55 0 ->
  reads rs (good_address p) (CreateAddressDescriptor p oa attrs).
Proof.
  intro H. unfold CreateAddressDescriptor.
  eapply reads_bind;[apply any_address|]. intros a _.
  eapply reads_bind with (P:=fun f => FaultRecord_statuscode f = Fault_None).
  { unfold NoFault,GPCNoFault.
    eapply reads_bind;[apply any_fault|]. intros f _.
    eapply reads_bind;[apply any_descriptor|]. intros d _.
    eapply reads_bind with (P:=fun _ => True).
    - eapply reads_bind;[apply any_gpc|]. intros g _. apply Returns. exact I.
    - intros g _. apply Returns. destruct f. reflexivity. }
  intros f C. apply Returns. destruct a. unfold good_address,IsFault,physical.
  cbn. rewrite C. repeat split; assumption.
Qed.

Lemma any_mecid rs w space :
  reads rs (fun _ => True) (AArch64_S1DisabledOutputMECID w Regime_EL10 space).
Proof.
  unfold AArch64_S1DisabledOutputMECID.
  destruct (eq_vec (S1TTWParams_emec w) ('b"0")); destruct space;
    try apply Lookup; apply Returns; exact I.
Qed.

Definition completed_address p (m:Mon (FaultRecord * AddressDescriptor)) :=
  exists f a, FaultRecord_statuscode f = Fault_None /\ good_address p a /\
    m = returnM (f,a).

Lemma checked_prefix {op : MemOp} rs p d f :
  reads rs (fun w => S1TTWParams_tgx w = TGx_4KB)
    (AArch64_GetS1TTWParams Regime_EL10 (AccessDescriptor_ss d) p) ->
  route_ready (clear_guard rs) -> width rs = 56 ->
  plain_gpr op d -> clean_fault d f -> stable_tag p ->
  (forall b k t, is_zero_subrange p (AArch64_AddrTop b k t) 56 = true) ->
  stage (fun t m => t = clear_guard rs /\ completed_address p m)
    rs (disabled f p d) (cons (Name InGuardedPage) nil).
Proof.
  intros R (U&L&Tr&_) W D (C&_) (Tag&Zero) Size.
  pose proof (proj1 (proj1 (proj1 D))) as G.
  unfold disabled,AArch64_S1DisabledOutput.
  eapply wrapped_bind;[apply any_address|]. intros a _.
  eapply wrapped_bind;[exact R|]. intros w _.
  apply Update. fold (clear_guard rs).
  eapply wrapped_bind;[apply any_full_address|]. intros oa _.
  eapply wrapped_bind;[apply any_attributes|]. intros attrs _.
  eapply wrapped_bind with (P:=fun b => b = false).
  { unfold and_boolM. eapply reads_bind;[exact (no_second_stage _ U L Tr)|].
    intros b ->. apply Returns. reflexivity. }
  intros b ->. rewrite G.
  eapply wrapped_bind with (P:=fun v => snd v = p /\ MemoryAttributes_memtype (fst v) = MemType_Device).
  { destruct attrs. destruct (eq_vec (S1TTWParams_mtx w) ('b"1"));
    destruct (eq_vec (S1TTWParams_tbi w) ('b"0"));
    apply Returns; split; try reflexivity; exact Tag. }
  intros (ma,v) (E&M). change (v = p) in E. subst v.
  eapply wrapped_bind;[exact (guarded_width _ W)|]. intros n ->.
  rewrite Size.
  eapply wrapped_bind with (P:=fun fault => FaultRecord_statuscode fault = Fault_None).
  { eapply reads_bind;[exact (gpr_aligned _ _ _ _ _ D)|]. intros b ->.
    apply Returns. destruct f. exact C. }
  intros fault H. rewrite H.
  eapply wrapped_bind;[apply created; destruct (AccessDescriptor_ss d); destruct oa; reflexivity|].
  intros addr A. eapply wrapped_bind;[apply any_mecid|]. intros id _.
  apply Stop. split;[reflexivity|].
  unfold completed_address. do 2 eexists. split;[|split;[|reflexivity]].
  - exact H.
  - destruct addr. exact A.
Qed.
Print Assumptions created.
Print Assumptions any_mecid.
Print Assumptions checked_prefix.
