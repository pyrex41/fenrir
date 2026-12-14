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
Require Import AddLink.
Require Import ParsedSum.
Require Import SuccessReady.
Lemma signed_residue (w:mword 64) :
  uint w = sint w mod modulus.
Proof.
  rewrite word_unsigned.
  change (bv_unsigned w = bv_wrap 64 (bv_swrap 64 (bv_unsigned w))).
  unfold bv_swrap,bv_wrap. rewrite Zminus_mod_idemp_l,Z.add_simpl_r.
  symmetry. apply bv_wrap_bv_unsigned.
Qed.
Print Assumptions signed_residue.

Definition returned_sum x y t :=
  ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\ sum_return x y t.
Theorem parsed_ready x y ram rs :
  I64 x -> I64 y -> I64 (x+y) -> command_ready rs -> request_buffer x y ram ->
  progresses regstate (enter_add ram ++ [normal_path])%list (returned_sum x y) rs.
Proof.
  intros X Y Sum R B.
  destruct (AddFlag.flag_correct x y X Y) as (Bad&Low).
  assert (Flag:AddFlag.overflow_bit x y = false).
  { destruct (AddFlag.overflow_bit x y) eqn:F;[exfalso;apply (proj1 Bad eq_refl);exact Sum|reflexivity]. }
  eapply segment_bind;[exact (enter_compiled_add x y ram rs X Y R B)|].
  intros t (Ready&Entry&Stack&A&C&_).
  assert (N:no_overflow t) by (unfold no_overflow;now rewrite A,C).
  destruct (normal_return t Entry N) as (Run&All).
  split;[exact Run|]. intros u H.
  destruct (successful_ready t u Ready Entry N H) as (Ret&Enc). split;[exact Ret|]. split;[exact Enc|].
  destruct (All u H) as (PC&Status&Link&SP&Val).
  destruct Entry as (_&(_&_&LR)&_).
  rewrite A,C, (Low Flag) in Val. rewrite LR in Link.
  exact (conj PC (conj Status (conj Link (conj (eq_trans SP Stack) Val)))).
Qed.
Print Assumptions parsed_ready.
