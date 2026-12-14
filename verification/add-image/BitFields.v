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
Definition unbias := fragment (ranged (page_writes (Name R4))) (wrapper_word 8).
Definition bit_fields rs b :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  register_lookup _PC rs = Ox"0000000000102A1C" /\ fetched rs (wrapper_word 9) /\
  uint (register_lookup R4 rs) = b /\ (b = 0 \/ b = 1).

Theorem unbias_fields rs value :
  digit_fields rs value ->
  progresses regstate [unbias]%list
    (fun t => bit_fields t (value-48) /\
     register_lookup R0 t = register_lookup R0 rs /\
     register_lookup R1 t = register_lookup R1 rs /\
     register_lookup R2 t = register_lookup R2 rs /\
     register_lookup R3 t = register_lookup R3 rs /\
     register_lookup R6 t = register_lookup R6 rs) rs.
Proof.
  intros (R&E&S&P&F&V&[Z|Z]); rewrite Z in V |- *.
  - assert (D:register_lookup R4 rs = Ox"0000000000000030").
    { apply bv_eq. rewrite <- word_unsigned. exact V. }
    eapply segment_step with (result:=pc_next (bit_0 (clear_branch rs))).
    + intro u. unfold unbias.
      rewrite (fragment_step _ _ _ _ (bit_0 (clear_branch rs))).
      * unfold pc_after,bit_0,reset,clear_branch. simplify_regs. reflexivity.
      * exact F.
      * intro pc. apply bit_safe.
      * intros pc s. apply bit_step_0. unfold clear_branch. simplify_regs. exact D.
      * unfold bit_0,reset,clear_branch. simplify_regs. exact E.
    + cbn [progresses]. unfold bit_fields,pc_next,bit_0,reset,clear_branch.
      split;[split;[preserve_ready;exact R|]|simplify_regs;now repeat split].
      unfold sp,fetched. simplify_regs. rewrite P.
      split;[exact E|]. split;[exact S|]. split;[reflexivity|].
      split;[vm_compute;reflexivity|]. split;[reflexivity|lia].
  - assert (D:register_lookup R4 rs = Ox"0000000000000031").
    { apply bv_eq. rewrite <- word_unsigned. exact V. }
    eapply segment_step with (result:=pc_next (bit_1 (clear_branch rs))).
    + intro u. unfold unbias.
      rewrite (fragment_step _ _ _ _ (bit_1 (clear_branch rs))).
      * unfold pc_after,bit_1,reset,clear_branch. simplify_regs. reflexivity.
      * exact F.
      * intro pc. apply bit_safe.
      * intros pc s. apply bit_step_1. unfold clear_branch. simplify_regs. exact D.
      * unfold bit_1,reset,clear_branch. simplify_regs. exact E.
    + cbn [progresses]. unfold bit_fields,pc_next,bit_1,reset,clear_branch.
      split;[split;[preserve_ready;exact R|]|simplify_regs;now repeat split].
      unfold sp,fetched. simplify_regs. rewrite P.
      split;[exact E|]. split;[exact S|]. split;[reflexivity|].
      split;[vm_compute;reflexivity|]. split;[reflexivity|lia].
Qed.
Print Assumptions unbias_fields.

Theorem first_binary_digit x y ram rs :
  command_ready rs -> request_buffer x y ram ->
  progresses regstate ((counter_path ++ [fetch_digit ram]) ++ [unbias])%list
    (fun t => bit_fields t (List.nth 0 (Request.request x y) 0 - 48) /\
     register_lookup R0 t = Ox"0000000000000000" /\
     register_lookup R1 t = Ox"0000000000000000" /\
     register_lookup R2 t = cmd_pointer /\
     register_lookup R3 t = Ox"0000000000000040" /\
     register_lookup R6 t = Ox"0000000000000002") rs.
Proof.
  intros R B. eapply segment_bind;[exact (counters_and_first_byte x y ram rs R B)|].
  intros t (F&A&C&D&E&G). eapply segment_map;[exact (unbias_fields t _ F)|].
  intros u (Bit&H0&H1&H2&H3&H6). rewrite H0,H1,H2,H3,H6.
  now repeat first [assumption|split].
Qed.
Print Assumptions first_binary_digit.
