(* Connect the argument bytes to the linked load, classifier, and setter. *)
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
Require Import SpaceChain SegmentBind.
Require Import SpaceCall SpaceSequence.
Require Import SpaceInvoke ArgumentBytes WindowRead DigitWindow ScanFinish
  SeparatorStage SeparatorRun.
From stdpp.bitvector Require Import definitions tactics.

Theorem argument_dispatch x y rs ram :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E90" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R19 rs = offset_word arg_base 0 ->
  arg_bytes x y ram ->
  progresses regstate (cons (fetch_separator ram)
    (cons (fragment (SailRoute.strict call_writes) space_call_word) space_ops))
    (fun t =>
       linked_space 32 = Some (uint (register_lookup R0 t)) /\
       (exists out last, whitespace_path t ram out last) /\
       forall out last, whitespace_path t ram out last ->
         out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out)
    rs.
Proof.
  intros R P E X Buffer.
  eapply segment_step with (result:=after_separator (Ox"20") rs).
  - intro t. apply (fetch_separator_iff arg_base (Ox"20") ram rs 13 t R E).
    + unfold SeparatorStage.separator_address. rewrite X.
      apply bv_eq;vm_compute;reflexivity.
    + exact P.
    + exact (separator_byte x y ram Buffer).
    + vm_compute. reflexivity.
  - apply space_invoke;unfold after_separator,pc_next,separator_final,clear_guard,
      mark_pair,reset,clear_branch.
    + preserve_ready. exact R.
    + simplify_regs. rewrite P. reflexivity.
    + simplify_regs. exact E.
    + simplify_regs. apply bv_eq;vm_compute;reflexivity.
Qed.
Print Assumptions argument_dispatch.

Require Import ScanResult.
(* A different reply must overwrite even an initially correct register. *)
Lemma changed_separator rs (ram:memory) (v:mword 8) :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E90" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R19 rs = offset_word arg_base 0 ->
  let changed := replace_byte ram (arg_base + 13) (uint v) in
  (exists last, fetch_separator changed rs last) /\
  forall last, fetch_separator changed rs last ->
    uint (register_lookup R0 last) = uint v.
Proof.
  intros R P E X changed.
  assert (K:forall t, fetch_separator changed rs t <-> t = after_separator v rs).
  { intro t. apply (fetch_separator_iff arg_base v changed rs 13 t R E).
    - unfold SeparatorStage.separator_address. rewrite X. apply bv_eq;vm_compute;reflexivity.
    - exact P.
    - unfold changed,replace_byte. reflexivity.
    - vm_compute. reflexivity. }
  split;[eexists;apply K;reflexivity|].
  intros last H. apply K in H. subst last.
  unfold after_separator,pc_next,separator_final. simplify_regs. apply widened_value.
Qed.
Print Assumptions changed_separator.

Lemma stale_space_rejected rs ram last :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E90" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R19 rs = offset_word arg_base 0 ->
  fetch_separator (replace_byte ram (arg_base+13) 14) rs last ->
  register_lookup R0 last <> Ox"0000000000000020".
Proof.
  intros R P E X H Stale.
  pose proof (proj2 (changed_separator rs ram (Ox"0E") R P E X) last H) as K.
  rewrite Stale in K. vm_compute in K. discriminate.
Qed.
Print Assumptions stale_space_rejected.
