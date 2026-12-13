(* The overflow wrapper selects application status one after the second call. *)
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

Require Import LocationRead LocationStage.
Require Import LocationFinish LocationWord LocateAfterPrefix.

Require Import LocationDecode.

Require Import ScanEntry ScanStart.

Require Import ScanPath ScanValues ScanRead ScanIndex.

Require Import ScanInputs ScanStage ScanReceive.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ScanDecode ScanReply.


Definition select_status rs last :=
  fragment (ranged (page_writes (Name R0))) (wrapper_word 46) rs last.

Theorem select_status_exact req rs :
  resumed true req rs 46 ->
  (exists last, select_status rs last) /\
  forall last, select_status rs last ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup R0 last = Ox"0000000000000001" /\ sp last = sp req /\
    register_lookup _PC last = Ox"0000000000102AB4" /\ fetched last (wrapper_word 47).
Proof.
  intros (R&E&P&_&S).
  assert (K:forall last, select_status rs last <-> last = pc_next (with_fd (clear_branch rs))).
  { intro last. unfold select_status.
    rewrite (fragment_step _ _ _ _ (with_fd (clear_branch rs))).
    - unfold pc_after,with_fd,reset,clear_branch. simplify_regs. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. replace (wrapper_word 46) with (console_word 2) by reflexivity. apply fd_safe.
    - intros pc s. replace (wrapper_word 46) with (console_word 2) by reflexivity. apply fd_step.
    - unfold with_fd,reset,clear_branch. simplify_regs. exact E. }
  split;[eexists;apply K;reflexivity|]. intros last H. apply K in H. subst last.
  unfold pc_next,with_fd,reset,clear_branch. split;[preserve_ready; exact R|].
  unfold sp,fetched. simplify_regs. rewrite P.
  split;[exact E|]. split;[reflexivity|]. split;[exact S|]. split;[reflexivity|vm_compute;reflexivity].
Qed.
Print Assumptions select_status_exact.
