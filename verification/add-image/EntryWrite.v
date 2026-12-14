(* The wrapper stores the runtime link before parsing the two operands. *)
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
Require Import CallerStage CallerRead.
Require Import CallerWord CallerFinish.
Require Import EntryWord RuntimeReturn.
Require Import EntryMemory EntryStage.
Definition link_saved rs := register_set SP_EL0 caller_slot (clear_guard rs).
Definition link_effects := List.app (word_effects caller_slot runtime_link)
  (cons (Changed (Name SP_EL0)) nil).
Lemma execute_save x y rs ram d :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  total (sample_layout x y) (fun q => q) d (link_saved rs) (link_ram ram) tt rs ram
    (link_rest caller_slot d runtime_link) link_effects.
Proof.
  intros R D. pose proof (link_walk rs d R D) as W.
  pose proof (ready_clear _ R) as (F&Route&Run&_).
  destruct (valid_fields _ (proj1 R)) as (_&P&_).
  destruct (valid_fields _ F) as (SP&_&Q&_).
  pose proof (caller_writable x y) as O.
  pose proof (clean_for_all_addresses _ _ D (running_profile _ Route Run) caller_slot) as C.
  destruct caller_facts as (_&_&I&_).
  pose proof (total_word _ rs ram _ d _ P Q (aligned_word _ _ _ O) O W I C) as Word.
  unfold link_rest,bind0,link_effects.
  eapply total_resume3 with (es:=word_effects caller_slot runtime_link)
    (suffix:=cons (Changed (Name SP_EL0)) nil) (t:=clear_guard rs) (x:=tt) (mid:=link_ram ram).
  - exact Word.
  - unfold sp0 in SP. apply ReadReg. rewrite SP. apply WriteReg. apply ReadReg.
    simplify_regs. rewrite (proj2 (proj2 Q)). apply Finished.
Qed.
Print Assumptions execute_save.
