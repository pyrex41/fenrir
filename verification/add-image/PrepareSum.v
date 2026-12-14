(* From the arithmetic return to the first formatter instruction. *)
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
Definition prepare_buffer := [choose_success; reserve_buffer; set_width]%list.
Definition format_entry z rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup _PC rs = Ox"0000000000102A54" /\
  uint (sp rs) = result_base /\ uint (register_lookup R0 rs) = z mod modulus /\
  uint (register_lookup R2 rs) = 64.

Lemma caller_allocation : uint (allocate_base caller_slot) = result_base.
Proof. vm_compute. reflexivity. Qed.
Print Assumptions caller_allocation.

Theorem prepare_sum x y rs :
  returned_sum x y rs ->
  progresses regstate prepare_buffer (format_entry (x+y)) rs.
Proof.
  intros (R&E&P&Flag&_&Stack&Val).
  pose proof (proj1 (proj1 (proj2 R))) as U.
  assert (S:sp0 rs) by (destruct R as ((_&(S&_)&_)&_);exact S).
  unfold prepare_buffer.
  eapply segment_step;[intro t;exact (choose_success_iff rs t U E P Flag)|].
  assert (A:sp0 (chosen rs)) by (unfold sp0,chosen,pc_next,fallthrough,reset,clear_branch;simplify_regs;exact S).
  assert (B:register_lookup __ThisInstrEnc (chosen rs) = __A64)
    by (unfold chosen,pc_next,fallthrough,reset,clear_branch;simplify_regs;exact E).
  assert (C:register_lookup _PC (chosen rs) = Ox"0000000000102A4C")
    by (unfold chosen,pc_next,fallthrough,reset,clear_branch;simplify_regs;rewrite P;reflexivity).
  eapply segment_step;[intro t;exact (reserve_buffer_iff _ t A B C)|].
  assert (D:register_lookup __ThisInstrEnc (reserved (chosen rs)) = __A64)
    by (unfold reserved,pc_next,allocated,reset,clear_branch;simplify_regs;exact B).
  assert (F:register_lookup _PC (reserved (chosen rs)) = Ox"0000000000102A50")
    by (unfold reserved,pc_next,allocated,reset,clear_branch;simplify_regs;rewrite C;reflexivity).
  eapply segment_step;[intro t;exact (set_width_iff _ t D F)|].
  cbn [progresses]. unfold format_entry,counted_output,reserved,chosen,pc_next,
    set_OutputCount,allocated,fallthrough,reset,clear_branch.
  split;[preserve_ready;exact R|]. unfold sp in Stack |- *. simplify_regs.
  rewrite P,Stack. split;[exact E|]. split;[reflexivity|]. split;[exact caller_allocation|].
  split;[now rewrite signed_residue,Val|reflexivity].
Qed.
Print Assumptions prepare_sum.
