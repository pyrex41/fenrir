(* WrapperRam — concrete wrapper entry for checked addition. *)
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
Require Import DiagnosticBytes Coq.Lists.List.
Definition command_region x y (p:Z) :=
  if (0x131000 <=? p) && (p <? 0x131000 + 129)
  then List.nth (Z.to_nat (p-0x131000)) (Request.request x y) 0
  else image_ram p.
Definition wrapper_ram x y :=
  store 8 (command_region x y) (uint info_slot) (uint cmd_pointer).

Lemma wrapper_info x y : points_to_input (wrapper_ram x y).
Proof.
  unfold points_to_input,wrapper_ram. apply readback.
  change (0 <= 0x131000 < 18446744073709551616). lia.
Qed.
Print Assumptions wrapper_info.

Lemma wrapper_request x y : I64 x -> I64 y -> request_buffer x y (wrapper_ram x y).
Proof.
  intros X Y. unfold request_buffer.
  apply readback_exact;[exact (proj1 (Request.placement x y X Y))|].
  intros i L. change (wrapper_ram x y (0x131000 + Z.of_nat i) =
    List.nth i (Request.request x y) 0).
  unfold wrapper_ram. rewrite unchanged.
  - unfold command_region.
    assert (A:(0x131000 <=? 0x131000 + Z.of_nat i) = true) by (apply Z.leb_le;lia).
    assert (B:(0x131000 + Z.of_nat i <? 0x131000 + 129) = true) by (apply Z.ltb_lt;lia).
    rewrite A,B. replace (0x131000 + Z.of_nat i - 0x131000) with (Z.of_nat i) by lia.
    now rewrite Nat2Z.id.
  - right. change (0x108000 + 8 <= 0x131000 + Z.of_nat i). lia.
Qed.
Print Assumptions wrapper_request.
