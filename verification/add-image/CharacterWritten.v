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
Require Import PutCharacter Segment SegmentLift SegmentBind FormatReady OutputFrame OutputDigit.
Definition write_character :=
  List.app (List.map (keep_second regstate memory) prepare_character) (cons put_character nil).

Theorem character_written initial ram rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  (j < 64)%nat -> uint (register_lookup R2 rs) = Z.of_nat (64-j) ->
  uint (sp rs) = result_base ->
  written_suffix initial ram result_base 64 u j ->
  progresses (regstate * memory) write_character
    (fun pair => let '(t,out) := pair in
      ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\ sp t = sp rs /\
      register_lookup R0 t = register_lookup R0 rs /\
      uint (register_lookup R2 t) = Z.of_nat (64-S j) /\
      register_lookup _PC t = Ox"0000000000102A64" /\ fetched t (wrapper_word 27) /\
      written_suffix initial out result_base 64 u (S j)) (rs,ram).
Proof.
  intros R E P Q L N Base Frame. unfold write_character.
  eapply segment_bind;[exact (lift_progress _ _ _ _ _ ram (character_ready rs u j R E P Q L N))|].
  intros [t m] [Facts Eq]. cbn [fst snd] in Facts,Eq. subst m.
  destruct Facts as (Digit&Index&Ready&Enc&Stack&Value&PC&Fetch).
  assert (B:uint (sp t) = result_base) by now rewrite Stack.
  assert (Bound:uint (sp t) + 64 <= 2^64) by (rewrite B;vm_compute;congruence).
  assert (Align:IsAligned__1 (sp t) 16 = true).
  { apply aligned_iff;[lia|]. rewrite B. reflexivity. }
  assert (Addr:uint (store_pointer t) = result_base + Z.of_nat (64-S j)).
  { unfold store_pointer. rewrite output_address by lia. now rewrite B,Index. }
  eapply segment_step;[intro next;exact (put_character_iff t ram (64-S j) next Ready Enc PC Align ltac:(lia) Addr)|].
  cbn [progresses]. unfold after_character,pc_next,clear_guard,mark_pair,reset,clear_branch.
  split;[preserve_ready;exact Ready|].
  unfold fetched,sp. simplify_regs. rewrite PC.
  split;[exact Enc|]. split;[exact Stack|]. split;[exact Value|]. split;[exact Index|].
  split;[reflexivity|]. split;[vm_compute;reflexivity|].
  rewrite <- B in Frame |- *. exact (output_update initial ram t u j L Bound Index Digit Frame).
Qed.
Print Assumptions character_written.
