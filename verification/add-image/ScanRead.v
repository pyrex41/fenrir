(* From the indexed byte read to all successful replies in ordinary RAM. *)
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
Require Import FullAddressProof SailContext.
Require Import TranslateChecked ReadStep SailReceive.
Require Import ScanReceive ScanTranslate ScanReply.
Definition single_octet p d :=
  AArch64_MemSingle_read__1 p 1 d true false >>= fun value =>
    BigEndian AccessType_GPR >>= fun be =>
    returnM (if be then reverse_endianness value else value).

Lemma octet_dispatch rs p d :
  AccessDescriptor_acctype d = AccessType_GPR ->
  IsAligned__1 p 1 = true ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false ->
  reaches rs (single_octet p d) (Mem_read p 1 d).
Proof.
  intros D A L. change (reaches rs (single_octet p d) (Mem_read__2 p 1 d false false)).
  unfold Mem_read__2. cbv zeta iota. rewrite A,D.
  eapply reaches_bind; [apply undef_constraint|]. intros c _.
  eapply reaches_bind; [apply undef_octet|]. intros w _.
  apply Consult. rewrite L. apply Here.
Qed.
Definition octet_identity p :=
  forall a, good_address p a -> byte_address p a.

Definition loaded_octet rs ram p d (v:mword 8) s (m:Mon (mword 8)) :=
  s = clear_guard rs /\ exists a, good_address p a /\
  byte_step ram p a d v
    (fun t rest => stage (fun u z => u = s /\ z = returnM v) t rest nil) s m.

Lemma read_octet rs ram p d (v:mword 8) :
  plain rs -> quiet (clear_guard rs) -> IsAligned__1 p 1 = true ->
  walk_for MemOp_LOAD rs p d -> octet_identity p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 1) ->
  reads (clear_guard rs) (fun b => b = false) (BigEndian AccessType_GPR) ->
  ram (uint p) = uint v ->
  stage (loaded_octet rs ram p d v) rs (single_octet p d)
    (cons (Name InGuardedPage) nil).
Proof.
  intros P Q B Walk I Debug Endian Bytes.
  unfold single_octet.
  eapply stage_sequence with (before:=nil) (after:=cons (Name InGuardedPage) nil);
    [exact (octet_translation _ _ d P B)|].
  intros t rest (->&R). destruct R as [k K].
  assert (S:stage (fun s m => s = clear_guard rs /\ exists a, good_address p a /\ m = k a)
    rs (AArch64_TranslateAddress p d true 1 >>= k) (cons (Name InGuardedPage) nil)).
  { eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
      [exact (translate_any_size 1 _ _ _ Walk Debug)|].
    intros s rest (->&a&H&->). apply Stop. split;[reflexivity|]. exists a. now split. }
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);[exact S|].
  intros s m (->&a&H&->).
  eapply stage_tail;[exact (K _ _ Q (proj1 H))|].
  split;[reflexivity|]. exists a. split;[exact H|].
  apply byte_continue;[apply octet_event;exact (proj1 (proj2 (I a H)))|exact (I a H)|exact Bytes|].
  eapply stage_bind;[exact Endian|]. intros b ->. apply Stop. now split.
Qed.
Print Assumptions octet_dispatch.
Print Assumptions read_octet.
