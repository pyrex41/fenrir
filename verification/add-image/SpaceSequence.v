(* Progress and preservation across the four flag operations and return. *)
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
Require Import TotalWord DerivedPair ReachedPair.
Require Import TotalPair PlainSave.
Require Import TotalSample TraceBytes.
Require Import SaveToSite SailRange SailWalkFull SailStore.
Require Import SiteReady SiteDecode SiteWrite.
Require Import SiteExecution SiteWalk.
Require Import SailGuarded SailReturnSafe.
Require Import HelperReturn.
Require Import HelperBytes PlainLoad SampleReload Reload ReloadPair.
Require Import DecodedReload.
Require Import ReporterReturn DiagnosticBytes Loaded.
Require Import WrapperSelect AfterReport.
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Require Import PrefixOutput ConsoleWords ConsoleMoves ConsoleJump ConsoleRoute WriteNumber.
Require Import WriteRequest.
Require Import HostReply ConsoleReturn.
Require Import PrefixRequest HostReturn.

Require Import LocationPage PrefixDelivered.

Require Import ReadWord SailReceive.

Require Import LocationRead.
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import LevelWord LevelStore.
Require Import IssueLevel ByteWrite StoreReturn QuietMemory FourWrite.
Require Import LevelStage OptionReturn SailGuarded SetterProjection QuietSetter.
Require Import AfterLevel SetterPath SetterPage SetterCall QuietMove.
Require Import SailLegal Segment SpaceDecode SpaceArithmetic SpaceConditional SpaceReturn
  SpaceDispatch SpaceSlice SpaceCover DispatchPath SailReturnSafe.
Require Import SpacePath.
From stdpp.bitvector Require Import definitions tactics.
Require Import SpaceChain SegmentBind.

Definition post_sub rs := space_at (Ox"0000000000101968") rs /\
  ProcState_Z (register_lookup PSTATE rs) = 'b"1".
Definition post_ccmp rs := space_at (Ox"000000000010196C") rs /\
  ProcState_C (register_lookup PSTATE rs) = 'b"0".
Definition post_cset rs := space_at (Ox"0000000000101970") rs /\
  register_lookup R0 rs = Ox"0000000000000001".

Lemma sub_progress rs : post_cmp rs ->
  progresses regstate (cons (fragment (ranged (page_writes (Name R0))) (Ox"51002400")) nil)
    post_sub rs.
Proof.
  intros ((R&P&E&L)&X&Zed). do_space sub_space sub_policy sub_effect P E.
  cbn [progresses]. unfold post_sub,space_at,pc_next.
  split;[split;[preserve_ready;exact R|]|];simplify_regs.
  - rewrite P. split;[reflexivity|now split].
  - exact Zed.
Qed.
Print Assumptions sub_progress.

Lemma ccmp_progress rs : post_sub rs ->
  progresses regstate (cons (fragment (ranged flag_writes) (Ox"7A441800")) nil)
    post_ccmp rs.
Proof.
  intros ((R&P&E&L)&Zed).
  destruct (proj1 (proj2 R)) as (_&_&_&Idle).
  do_space ccmp_space ccmp_policy ccmp_effect P E.
  cbn [progresses]. unfold post_ccmp,space_at,pc_next.
  split;[split;[preserve_ready;apply flags_ready;preserve_ready;exact R|]|];
    unfold write_flags;simplify_regs.
  - rewrite P. split;[reflexivity|now split].
  - destruct (register_lookup PSTATE rs). apply bv_eq;vm_compute;reflexivity.
Qed.
Print Assumptions ccmp_progress.

Lemma cset_progress rs : post_ccmp rs ->
  progresses regstate (cons (fragment (ranged (page_writes (Name R0))) (Ox"1A9F87E0")) nil)
    post_cset rs.
Proof.
  intros ((R&P&E&L)&Carry).
  destruct (proj1 (proj2 R)) as (_&_&_&Idle).
  do_space cset_space cset_policy cset_effect P E.
  cbn [progresses]. unfold post_cset,space_at,pc_next.
  split;[split;[preserve_ready;exact R|]|];simplify_regs.
  - rewrite P. split;[reflexivity|now split].
  - reflexivity.
Qed.
Print Assumptions cset_progress.

Lemma ret_progress rs : post_cset rs ->
  progresses regstate (cons space_return nil) space_exit rs.
Proof.
  intros ((R&P&E&L)&One).
  eapply segment_step with (result:=space_back (clear_branch rs)).
  - intro t. apply space_return_iff;[exact (proj1 (proj1 R))|exact L|exact P|exact E].
  - cbn [progresses]. unfold space_exit,space_at,space_back,reset,clear_branch.
    split;[split;[preserve_ready;exact R|]|];simplify_regs.
    + split;[reflexivity|now split].
    + exact One.
Qed.
Print Assumptions ret_progress.

Lemma bind_head (op:transition regstate) steps post pre rs :
  progresses regstate (cons op nil) pre rs ->
  (forall t, pre t -> progresses regstate steps post t) ->
  progresses regstate (cons op steps) post rs.
Proof. exact (segment_bind regstate pre post (cons op nil) steps rs). Qed.
Print Assumptions bind_head.

Theorem classifier_progress rs :
  space_at (Ox"0000000000101960") rs ->
  register_lookup R0 rs = Ox"0000000000000020" ->
  progresses regstate space_ops space_exit rs.
Proof.
  intros A X. unfold space_ops.
  eapply bind_head;[exact (cmp_progress rs A X)|]. intros a H.
  eapply bind_head;[exact (sub_progress a H)|]. intros b K.
  eapply bind_head;[exact (ccmp_progress b K)|]. intros c M.
  eapply bind_head;[exact (cset_progress c M)|]. exact ret_progress.
Qed.
Print Assumptions classifier_progress.

(* The local result is derived from the actual returned register. *)
Theorem space_to_setter rs ram :
  space_at (Ox"0000000000101960") rs ->
  register_lookup R0 rs = Ox"0000000000000020" ->
  progresses regstate space_ops
    (fun t =>
       linked_space 32 = Some (uint (register_lookup R0 t)) /\
       (exists out last, whitespace_path t ram out last) /\
       forall out last, whitespace_path t ram out last ->
         out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out)
    rs.
Proof.
  intros A X. eapply segment_map;[exact (classifier_progress rs A X)|].
  intros t ((R&P&E&L)&One).
  assert (K:linked_space 32 = Some (uint (register_lookup R0 t))).
  { rewrite One. exact (proj1 separator_selected). }
  split;[exact K|].
  exact (classifier_dispatch t ram 32 R P E ltac:(split;vm_compute;congruence)
    (or_intror eq_refl) K).
Qed.
Print Assumptions space_to_setter.
