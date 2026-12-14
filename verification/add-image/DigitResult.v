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
Lemma digit_run x y rs ram pc i last :
  ready_at rs -> register_lookup R2 rs = request_at i ->
  (i <= 128)%nat -> request_buffer x y ram ->
  (byte_run ram (reset rs) (__DecodeA64 pc (wrapper_word 7)) last tt <->
   last = digit_final (mark_pair 633 rs) (request_octet x y i)).
Proof.
  intros R B L In. pose proof (decode_digit x y rs ram pc i R B L In) as Dec.
  split.
  - intro Run. destruct (stage_only _ _ _ _ _ _ _ _ Dec Run) as (s&m&(->&Ready&d&G&->&Read)&K).
    destruct (stage_only _ _ _ _ _ _ _ _ (finish_digit _ _ _ _ _ Ready Read) K)
      as (t&z&H&End). now apply (digit_reply _ _ _ _ _ _ _ _ H).
  - intros ->. eapply stage_result;[exact Dec|].
    intros s m (->&Ready&d&G&->&Read).
    eapply stage_result;[exact (finish_digit _ _ _ _ _ Ready Read)|].
    intros t z H. apply (digit_reply _ _ _ _ _ _ _ _ H). reflexivity.
Qed.

Print Assumptions digit_run.
Definition fetch_digit ram rs last :=
  fetched rs (wrapper_word 7) /\ exists z t,
    sexec rs (write_reg __BranchTaken false) z tt /\
    byte_run ram (reset z) (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 7)) t tt /\
    increment t last.
Definition after_digit x y rs i :=
  pc_next (digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)).

Theorem fetch_digit_iff x y ram rs i last :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R2 rs = request_at i -> register_lookup _PC rs = Ox"0000000000102A14" ->
  request_buffer x y ram -> (i <= 128)%nat ->
  (fetch_digit ram rs last <-> last = after_digit x y rs i).
Proof.
  intros R E B P In L.
  assert (K:forall t, byte_run ram (reset (clear_branch rs))
    (__DecodeA64 (uint (register_lookup _PC rs)) (wrapper_word 7)) t tt <->
    t = digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)).
  { intro t. apply digit_run;try assumption;unfold clear_branch.
    - preserve_ready. exact R.
    - simplify_regs. exact B. }
  assert (A: increment (digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)) last
           <-> last = after_digit x y rs i).
  { rewrite move_pc;unfold after_digit,pc_after,digit_final,clear_guard,mark_pair,reset,clear_branch;
    simplify_regs;[reflexivity|exact E]. }
  split.
  - intros (_&z&t&Clear&Run&End). apply clear_step in Clear. subst z.
    apply K in Run. subst t. now apply A.
  - intro Last. split;[unfold fetched; rewrite P; vm_compute; reflexivity|].
    exists (clear_branch rs),(digit_final (mark_pair 633 (clear_branch rs)) (request_octet x y i)).
    split;[apply clear_step;reflexivity|]. split;[apply K;reflexivity|now apply A].
Qed.

Print Assumptions fetch_digit_iff.
