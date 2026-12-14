(* WrapperSeed — concrete wrapper entry for checked addition. *)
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

Require Import DigitDecode DigitRead DigitWindow DigitStage DigitFinish EntryBuffer ScanResult.
Require Import InputAdvance DigitResult DigitBounds CounterReady CounterPath InputRead Segment SegmentBind CallerRead.
Require Import DigitFields BitStep.
Require Import ReadyFlags BitFields BitFlags BitBranch BitDecision.
Require Import CompareRoute.

Require Import ToAccumulator AppendStep AppendMath ParserGap.
Require Import AppendFields CursorStep.
Require Import CursorFields.
Require Import Request DigitPath CountLink CountResult ParserSuffix.
Require Import ParserInvariant CountStep.
Require Import PrefixPass RepeatStep RepeatLink Countdown.
Require Import PassLoop.
Require Import OuterCount ReadOperand PairBranch.
Require Import ParsePair.
Require Import EndWords SignedPair.
Require Import EndLoad EndTest.
Require Import EndPath AddEntry.
Require Import AddLink.
Require Import ParsedSum.
Require Import SuccessReady.
Require Import ParsedReady SuccessBranch OutputAllocate OutputCount BufferSteps ResultStore.
Require Import PrepareSum SegmentLift FormatLoop BufferReady.
Require Import ResultWords ResultSteps ResultCallPath SendPayload ParsedBuffer.
Require Import SendResult WrapperReturn ResultFrame.
(* A concrete witness for the wrapper boundary, independent of the input.
   Establishing that the loader constructs this profile is separate. *)
Definition wrapper_seed := candidate (sample_layout 0 0) 0 0.
Definition wrapper_registers :=
  register_set _PC (Ox"00000000001000EC")
    (register_set SP_EL0 (Ox"0000000000140000")
      (register_set R0 info_slot wrapper_seed)).

Lemma seed_profile : ready_at wrapper_seed /\ register_lookup __ThisInstrEnc wrapper_seed = __A64.
Proof.
  set (l:=sample_layout 0 0).
  destruct (entry_possible (SailJoin.word 0) (SailJoin.word 0) (frame l)) as (H&_).
  destruct (change_width _ (idle_entry _ H) (input_profile l 0 0))
    as ((_&(U&G&_)&_&E&_&SP)&Tr&W&Labels&Fields&Idle).
  split;[|exact E]. split.
  - split;[exact (conj U G)|]. split;[exact (conj SP (conj Fields Idle))|].
    split;[exact Labels|]. unfold wrapper_seed,candidate,with_width,old_call,idle,begin_call,invoke,start,inputs,mte_off.
    simplify_regs. exact core_mte.
  - split;[exact (conj U (conj Labels (conj Tr Idle)))|].
    split.
    + unfold wrapper_seed,candidate,with_width,old_call,idle,begin_call,invoke,running_fields.
      simplify_regs. apply running_fields_start.
    + split;[exact W|]. unfold wrapper_seed,candidate,with_width,old_call,idle,begin_call,invoke,start,inputs.
      simplify_regs. reflexivity.
Qed.
Print Assumptions seed_profile.

Theorem wrapper_initialized :
  ready_at wrapper_registers /\ register_lookup __ThisInstrEnc wrapper_registers = __A64 /\
  sp wrapper_registers = Ox"0000000000140000" /\
  register_lookup _PC wrapper_registers = Ox"00000000001000EC" /\
  register_lookup R0 wrapper_registers = info_slot.
Proof.
  unfold wrapper_registers. split;[preserve_ready;exact (proj1 seed_profile)|].
  unfold sp. simplify_regs. split;[exact (proj2 seed_profile)|]. repeat split.
Qed.
Print Assumptions wrapper_initialized.
