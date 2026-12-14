(* Decode the reporter save from the actual parser continuation. *)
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
Require Import ResultDelivery ReleasePath ReleaseSteps ReleaseWords ClearValue RecoverSlot.
Require Import RuntimeReturn ReturnStatus CallerCompletion QuietWrapper.

Require Import StartupBind WrapperSeed WrapperRam SuccessExit EntryMemory InputPath.
Require Import ReporterReady WrapperChecked.
Lemma reporter_decode rs : reporter_ready rs -> routed_plain_save rs.
Proof.
  intros (((D&S&L&_)&_)&_&_&Stack&_).
  apply decoded_plain.
  - split;[exact D|]. split;[exact S|]. split;[exact L|].
    rewrite Stack. vm_compute. reflexivity.
  - rewrite Stack. vm_compute. reflexivity.
Qed.
Print Assumptions reporter_decode.

Definition overflow_command ram rs :=
  strings ram /\ load 8 ram (uint caller_slot) = uint runtime_link /\
  progresses regstate (enter_add ram ++ (cons overflow_prefix nil))%list
    (fun t => reporter_ready t /\ routed_plain_save t) rs.

Theorem wrapper_overflow x y : I64 x -> I64 y -> ~ I64 (x+y) ->
  wrapper_continues overflow_command x y (wrapper_ram x y) wrapper_registers.
Proof.
  intros X Y Bad. destruct wrapper_initialized as (R&E&S&P&B).
  apply continue_startup;try assumption.
  - exact (wrapper_info x y).
  - intros u Ready. split;[apply save_keeps_strings, wrapper_strings|].
    split;[exact (proj1 (saved_link_bytes _))|].
    eapply segment_map.
    + exact (parsed_reporter_ready x y _ u X Y Bad Ready
        (proj1 (preserved_request x y _ X Y (wrapper_request x y X Y)))).
    + intros t T. exact (conj T (reporter_decode t T)).
Qed.
Print Assumptions wrapper_overflow.
