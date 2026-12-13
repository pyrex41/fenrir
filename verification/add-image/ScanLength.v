(* Carry all allowed replies through the compiled byte register update. *)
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

Require Import ScanFinish ScanRun.

Require Import ScanResult ScanDecision ScanIncrement ScanBranch ScanTotal.
Require Import ScanFetch.

Require Import ScanFields.

Require Import ScanTrim.

Definition trim rs last :=
  fragment (SailRoute.strict (page_writes (Name R1))) (wrapper_word 44) rs last.

Theorem trim_exact l rs :
  loop_exit l rs ->
  (exists last, trim rs last) /\
  forall last, trim rs last ->
    positioned l (List.length Application.site) (Ox"0000000000102AAC") last /\
    fetched last (wrapper_word 45).
Proof.
  intros (R&E&S&B&I&P).
  assert (N:register_lookup R1 rs = Ox"000000000000002F").
  { apply bv_eq. rewrite word_unsigned in I. exact I. }
  assert (K:forall last, trim rs last <-> last = pc_next (trimmed (clear_branch rs))).
  { intro last. unfold trim. rewrite (fragment_step _ _ _ _ (trimmed (clear_branch rs))).
    - unfold pc_after,trimmed,reset,clear_branch. simplify_regs. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply trim_safe.
    - intros pc s. apply trim_step. unfold clear_branch. simplify_regs. exact N.
    - unfold trimmed,reset,clear_branch. simplify_regs. exact E. }
  split;[eexists;apply K;reflexivity|]. intros last H. apply K in H. subst last.
  unfold positioned,fetched,pc_next,trimmed,reset,clear_branch. split.
  - split;[preserve_ready;exact R|]. unfold sp. simplify_regs. rewrite P.
    split;[exact E|]. split;[exact S|]. split;[exact B|]. split;reflexivity.
  - simplify_regs. rewrite P. vm_compute. reflexivity.
Qed.
Print Assumptions trim_exact.
