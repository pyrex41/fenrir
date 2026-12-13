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

Require Import ScanResult ScanDecision ScanIncrement ScanBranch ScanTotal.
Definition positioned l i pc rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = frame l /\
  register_lookup R0 rs = source_pointer /\ uint (register_lookup R1 rs) = Z.of_nat i /\
  register_lookup _PC rs = pc.
Definition loop_head l i := positioned l i (Ox"0000000000102A9C").
Definition loop_exit l := positioned l (S (List.length Application.site)) (Ox"0000000000102AA8").

Definition fetch_byte ram rs last :=
  fetched rs (wrapper_word 41) /\ exists z t,
    sexec rs (write_reg __BranchTaken false) z tt /\
    byte_run ram (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 41)) t tt /\
    increment t last.
Definition after_byte rs i :=
  pc_next (byte_final (mark_pair 656 (clear_branch rs)) (image_octet i)).

Theorem fetch_byte_iff l ram rs i last :
  loop_head l i rs -> scan_inputs ram -> (i <= List.length Application.site)%nat ->
  (fetch_byte ram rs last <-> last = after_byte rs i).
Proof.
  intros (R&E&S&B&I&P) In L.
  assert (K:forall t, byte_run ram (reset (clear_branch rs))
    (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 41)) t tt <->
    t = byte_final (mark_pair 656 (clear_branch rs)) (image_octet i)).
  { intro t. apply byte_result;try assumption;unfold clear_branch.
    - preserve_ready. exact R.
    - simplify_regs. exact B.
    - simplify_regs. exact I. }
  assert (A: increment (byte_final (mark_pair 656 (clear_branch rs)) (image_octet i)) last
           <-> last = after_byte rs i).
  { rewrite move_pc;unfold after_byte,pc_after,byte_final,clear_guard,mark_pair,reset,clear_branch;
    simplify_regs;[reflexivity|exact E]. }
  split.
  - intros (_&z&t&Clear&Run&End). apply clear_step in Clear. subst z.
    apply K in Run. subst t. now apply A.
  - intro Last. split;[unfold fetched; rewrite P; vm_compute; reflexivity|].
    exists (clear_branch rs),(byte_final (mark_pair 656 (clear_branch rs)) (image_octet i)).
    split;[apply clear_step;reflexivity|]. split;[apply K;reflexivity|now apply A].
Qed.

Lemma after_byte_fields l i rs :
  loop_head l i rs ->
  positioned l i (Ox"0000000000102AA0") (after_byte rs i) /\
  register_lookup R2 (after_byte rs i) = widened (image_octet i).
Proof.
  intros (R&E&S&B&I&P).
  unfold positioned,after_byte,pc_next,byte_final,clear_guard,mark_pair,reset,clear_branch.
  split;[split;[preserve_ready;exact R|]|simplify_regs;reflexivity].
  unfold sp. simplify_regs. rewrite P. now repeat first [assumption|split|reflexivity].
Qed.
Print Assumptions fetch_byte_iff.
Print Assumptions after_byte_fields.
