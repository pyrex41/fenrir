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

Require Import FormatIssue ByteReply OutputRun ScanReply ByteWrite ResultStore.

Require Import StoreReturn FormatByte.
Require Import DecodeOutput.
Definition put_character (a b:regstate * memory) :=
  let '(rs,ram) := a in let '(last,out) := b in
  fetched rs (wrapper_word 26) /\ exists z t,
    sexec rs (write_reg __BranchTaken false) z tt /\
    output_run ram (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 26)) out t tt /\
    increment t last.
Definition after_character rs := pc_next (clear_guard (mark_pair 663 (clear_branch rs))).

Theorem put_character_iff rs ram i next :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A60" ->
  IsAligned__1 (sp rs) 16 = true ->
  (i < 64)%nat -> uint (store_pointer rs) = result_base + Z.of_nat i ->
  (put_character (rs,ram) next <-> next = (after_character rs,stored_ram ram rs)).
Proof.
  intros R E P Align L Addr. destruct next as [last out].
  assert (Ready:ready_at (clear_branch rs)) by (unfold clear_branch;preserve_ready;exact R).
  assert (Al:IsAligned__1 (sp (clear_branch rs)) 16 = true)
    by (unfold sp,clear_branch;simplify_regs;exact Align).
  assert (Ptr:store_pointer (clear_branch rs) = store_pointer rs)
    by (unfold store_pointer,sp,clear_branch;simplify_regs;reflexivity).
  assert (Mem:stored_ram ram (clear_branch rs) = stored_ram ram rs)
    by (unfold stored_ram;rewrite Ptr;unfold store_value,clear_branch;simplify_regs;reflexivity).
  assert (A:increment (clear_guard (mark_pair 663 (clear_branch rs))) last
           <-> last = after_character rs).
  { rewrite move_pc;unfold after_character,pc_after,clear_guard,mark_pair,reset,clear_branch;
    simplify_regs;[reflexivity|exact E]. }
  pose proof (fun t => output_exact (clear_branch rs) ram (uint (register_lookup _PC rs)) i out t
    Ready Al L ltac:(now rewrite Ptr)) as K.
  split.
  - intros (_&z&t&Clear&Run&End). apply clear_step in Clear. subst z.
    apply K in Run. destruct Run as (->&M). apply A in End. now rewrite End,M,Mem.
  - intro H. injection H as H1 H2. split;[unfold fetched; rewrite P; vm_compute; reflexivity|].
    exists (clear_branch rs),(clear_guard (mark_pair 663 (clear_branch rs))).
    split;[apply clear_step;reflexivity|]. split;[apply K; now rewrite Mem|now apply A].
Qed.
Print Assumptions put_character_iff.
