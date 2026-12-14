(* Read the command pointer from the incoming information block. *)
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

Require Import LocationRead.
Require Import InputRead InputStage.
Require Import InputFinish EntryParser ScanEntry CallerRead.
Definition command_ready rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = caller_slot /\ register_lookup R2 rs = cmd_pointer /\
  register_lookup _PC rs = Ox"0000000000102A00" /\ fetched rs (wrapper_word 2).
Definition to_command s :=
  (exists u, increment (input_loaded s) u) /\
  forall u, increment (input_loaded s) u -> command_ready u.

Lemma advance_input rs :
  parser_ready rs -> to_command (mark_pair 630 (clear_branch rs)).
Proof.
  intros (R&E&S&B&P&F).
  set (s:=input_loaded (mark_pair 630 (clear_branch rs))).
  assert (Enc:register_lookup __ThisInstrEnc s = __A64).
  { unfold s,input_loaded,clear_guard,mark_pair,reset,clear_branch. simplify_regs. exact E. }
  assert (K:forall u, increment s u <-> u = pc_next s).
  { intro u. rewrite (move_pc _ _ Enc). unfold pc_after,s,input_loaded,clear_guard,
      mark_pair,reset,clear_branch. simplify_regs. reflexivity. }
  split;[eexists;apply K;reflexivity|]. intros u H. apply K in H. subst u.
  unfold command_ready,pc_next,s,input_loaded,clear_guard,mark_pair,reset,clear_branch.
  split;[preserve_ready;exact R|]. unfold sp,fetched. simplify_regs. rewrite P.
  split;[exact E|]. split;[exact S|]. split;[reflexivity|]. vm_compute. now repeat split.
Qed.
Print Assumptions advance_input.
