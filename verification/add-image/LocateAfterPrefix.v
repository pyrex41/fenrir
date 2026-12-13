(* Connect the first write to the overflow path. *)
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

Definition locate rs s :=
  fragment (strict (page_writes (Name R0))) (wrapper_word 38) rs s.

Theorem locate_after_prefix write l ram c :
  prefix_delivered write l ram c ->
  forall rs, call_write c rs ->
  forall last out n chunk, written write ram rs last out n chunk ->
    (exists s, locate last s) /\
    forall s, locate last s ->
      ready_at s /\ register_lookup __ThisInstrEnc s = __A64 /\
      sp s = frame l /\ uint (register_lookup _PC s) = Application.addr 39 /\
      uint (register_lookup R0 s) + 88 = Image.slot /\ fetched s (wrapper_word 39).
Proof.
  intros (_&All) rs Run last out n chunk W.
  destruct (proj2 (All rs Run) last out n chunk W)
    as ((R&E&P&_)&_&_&_&Stack&_).
  change (register_lookup _PC last = Ox"0000000000102A90") in P.
  unfold locate. split;[eexists;apply (location_page_iff _ _ P E);reflexivity|].
  intros s Step. apply (location_page_iff _ _ P E) in Step. subst s. split.
  - unfold page_state,pc_next,location_reg,reset,clear_branch. preserve_ready. exact R.
  - unfold page_state,pc_next,location_reg,reset,clear_branch,sp,fetched. simplify_regs.
    rewrite P. split;[exact E|]. split;[exact Stack|]. vm_compute. now repeat split.
Qed.
Print Assumptions locate_after_prefix.
