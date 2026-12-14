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
Definition call_add := fragment (SailRoute.strict call_writes) (wrapper_word 19).

Lemma add_link x y rs t :
  call_ready x y rs -> (call_add rs t <-> t = addition_state (clear_branch rs)).
Proof.
  intros (R&E&S0&A&B&P&F). pose proof (proj1 (proj1 R)) as D.
  unfold call_add. rewrite (fragment_step _ _ _ _ (addition_state (clear_branch rs))).
  - unfold pc_after,addition_state. simplify_regs. reflexivity.
  - exact F.
  - intro pc. apply addition_safe;unfold direct,user_branch,clear_branch in *;simplify_regs;assumption.
  - intros pc s. apply addition_step;unfold direct,user_branch,clear_branch in *;simplify_regs;assumption.
  - unfold addition_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions add_link.

Definition callee x y t :=
  ready_at t /\ entry_state t /\ sp t = caller_slot /\
  sint (register_lookup R1 t) = x /\ sint (register_lookup R0 t) = y /\
  fetched t (at_body 0).

Lemma ready_entry rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102AD0" ->
  register_lookup R30 rs = Ox"0000000000102A48" ->
  register_lookup __BranchTaken rs = false -> entry_state rs.
Proof.
  intros (((U&G)&(SP&_)&_)&_&(ED&M&_)&_) E P L B.
  unfold entry_state. split.
  - unfold live. rewrite ED,M. vm_compute. reflexivity.
  - exact (conj (conj U (conj G L)) (conj P (conj E (conj B SP)))).
Qed.
Print Assumptions ready_entry.

Definition enter_add ram :=
  (parse_checked ram ++ [call_add; fun rs t => sexec rs (write_reg __BranchTaken false) t tt])%list.

Theorem enter_compiled_add x y ram rs :
  I64 x -> I64 y -> command_ready rs -> request_buffer x y ram ->
  progresses regstate (enter_add ram) (callee x y) rs.
Proof.
  intros X Y R B. unfold enter_add.
  eapply segment_bind;[exact (checked_request x y ram rs X Y R B)|].
  intros t H. eapply segment_step;[intro u;exact (add_link x y t u H)|].
  eapply segment_step;[intro u;apply clear_step|].
  destruct H as (Ready&E&S0&A&Y0&P&F).
  cbn [progresses]. unfold callee,addition_state,clear_branch,reset.
  split;[preserve_ready;exact Ready|]. split.
  - apply ready_entry;[preserve_ready;exact Ready|..];simplify_regs;first [exact E|reflexivity].
  - unfold sp,fetched. simplify_regs. split;[exact S0|]. split;[exact A|].
    split;[exact Y0|vm_compute;reflexivity].
Qed.
Print Assumptions enter_compiled_add.
