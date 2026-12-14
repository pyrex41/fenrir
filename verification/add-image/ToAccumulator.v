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

Require Import DigitDecode DigitRead DigitWindow DigitStage DigitFinish EntryBuffer ScanResult.
Require Import InputAdvance DigitResult DigitBounds CounterReady CounterPath InputRead Segment SegmentBind CallerRead.
Require Import DigitFields BitStep.
Require Import ReadyFlags BitFields BitFlags BitBranch BitDecision.
Require Import CompareRoute.

Definition accumulator_ready rs b :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup _PC rs = Ox"0000000000102A24" /\ fetched rs (wrapper_word 11) /\
  uint (register_lookup R4 rs) = b /\ (b = 0 \/ b = 1).

Theorem to_accumulator rs b :
  bit_fields rs b ->
  progresses regstate [check_bit;check_high]%list
    (fun t => accumulator_ready t b /\
     register_lookup R0 t = register_lookup R0 rs /\
     register_lookup R1 t = register_lookup R1 rs /\
     register_lookup R2 t = register_lookup R2 rs /\
     register_lookup R3 t = register_lookup R3 rs /\
     register_lookup R6 t = register_lookup R6 rs) rs.
Proof.
  intros (R&E&S&P&F&V&B).
  eapply segment_step;[intro t;exact (test_run rs t F E)|].
  pose proof (test_ready rs R) as Ready.
  eapply segment_step with (result:=high_result (test_result rs)).
  - intro t. apply high_run.
    + unfold fetched,test_result,pc_next,compared,reset,clear_branch.
      simplify_regs. rewrite P. vm_compute. reflexivity.
    + unfold test_result,pc_next,compared,reset,clear_branch. simplify_regs. exact E.
    + exact (proj1 (proj1 (proj2 Ready))).
    + unfold test_result,pc_next. unfold valid_flags at 1.
      rewrite irrelevant_register_set by reflexivity.
      pose proof (comparison_flags (clear_branch rs) (register_lookup R4 (clear_branch rs))) as H.
      apply H. unfold clear_branch. simplify_regs. now rewrite V.
  - cbn [progresses]. unfold accumulator_ready,high_result,pc_next,reset,clear_branch.
    split;[split;[preserve_ready;exact Ready|]|].
    + unfold test_result,pc_next,compared,sp,fetched,reset,clear_branch. simplify_regs.
      rewrite P. split;[exact E|]. split;[exact S|]. split;[reflexivity|].
      split;[vm_compute;reflexivity|]. now split.
    + unfold test_result,pc_next,compared,reset,clear_branch. simplify_regs. now repeat split.
Qed.
Print Assumptions to_accumulator.
Theorem first_accumulator x y ram rs :
  command_ready rs -> request_buffer x y ram ->
  progresses regstate (((counter_path ++ [fetch_digit ram]) ++ [unbias]) ++ [check_bit;check_high])%list
    (fun t => accumulator_ready t (List.nth 0 (Request.request x y) 0 - 48) /\
     register_lookup R0 t = Ox"0000000000000000" /\
     register_lookup R1 t = Ox"0000000000000000" /\
     register_lookup R2 t = cmd_pointer /\
     register_lookup R3 t = Ox"0000000000000040" /\
     register_lookup R6 t = Ox"0000000000000002") rs.
Proof.
  intros R B. eapply segment_bind;[exact (first_binary_digit x y ram rs R B)|].
  intros t (F&A&C&D&E&G). eapply segment_map;[exact (to_accumulator t _ F)|].
  intros u (Bit&H0&H1&H2&H3&H6). rewrite H0,H1,H2,H3,H6.
  now repeat first [assumption|split].
Qed.
Print Assumptions first_accumulator.
