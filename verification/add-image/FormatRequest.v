(* One byte at the current command cursor. *)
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
Require Import ScanOffset ScanByteWord ScanReceive ScanRead.
Require Import ScanStage.
Require Import FormatByte FormatStoreWord UnsignedIndex.

Require Import FormatIssue FormatReady Segment SegmentBind OutputFrame OutputDigit.

Theorem prepared_request initial ram rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  (j < 64)%nat -> uint (register_lookup R2 rs) = Z.of_nat (64-j) ->
  uint (sp rs) + 64 <= 2^64 -> IsAligned__1 (sp rs) 16 = true ->
  written_suffix initial ram (uint (sp rs)) 64 u j ->
  progresses regstate prepare_character
    (fun t => fetched t (wrapper_word 26) /\
      stage (fun s m => s = mark_pair 663 (clear_branch t) /\
        exists p d b, plain_gpr MemOp_STORE d /\ m = emit_at p d b /\
          written_suffix initial (replace_byte ram (uint p) (uint b))
            (uint (sp rs)) 64 u (S j))
        (reset (clear_branch t))
        (__DecodeA64 (uint (register_lookup _PC t)) (wrapper_word 26))
        (cons (Name SEE) nil)) rs.
Proof.
  intros R E P Q L N Bound Align Frame.
  eapply segment_map;[exact (character_ready rs u j R E P Q L N)|].
  intros t (Digit&Index&Ready&_&Stack&_&_&Fetch).
  split;[exact Fetch|].
  rewrite <- Stack in Bound,Align,Frame |- *.
  eapply refine_stage;[apply issue_character|].
  - unfold clear_branch;preserve_ready;exact Ready.
  - unfold sp,clear_branch;simplify_regs;exact Align.
  - intros s m (->&d&Kind&->). split;[reflexivity|].
    eexists. exists d. eexists. split;[exact Kind|]. split;[reflexivity|].
    unfold sp,mark_pair,reset,clear_branch. simplify_regs.
    exact (output_update initial ram t u j L Bound Index Digit Frame).
Qed.
Print Assumptions prepared_request.
