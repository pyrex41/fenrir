(* From the compiled byte store to all successful replies in ordinary RAM. *)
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
Require Import ByteDispatch ScanRead.

Require Import ByteReply.
Lemma stage_after_reads A rs (goal m:Mon A) (Q:regstate -> Mon A -> Prop) ws :
  reaches rs goal m -> stage Q rs goal ws -> stage Q rs m ws.
Proof.
  intro H. induction H;[auto|intro S;apply Inspect;auto|intro S;apply Resolve;auto].
Qed.

Definition stored_byte rs ram p d v s m :=
  s = clear_guard rs /\ stores_byte ram (replace_byte ram (uint p) (uint (v:mword 8))) p d v m.

Lemma stage_then A rs (P Q:regstate -> Mon A -> Prop) m before after :
  stage P rs m before ->
  (forall t rest, P t rest -> stage Q t rest after) ->
  stage Q rs m (List.app before after).
Proof.
  intros H K. induction H; [now apply K|now apply Inspect|now apply Update|now apply Resolve].
Qed.
Print Assumptions stage_then.

Lemma write_octet rs ram p d (v:mword 8) :
  plain rs -> quiet (clear_guard rs) -> IsAligned__1 p 1 = true ->
  walk_for MemOp_STORE rs p d -> octet_identity p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 1) ->
  stage (stored_byte rs ram p d v) rs (store_octet p d v)
    (cons (Name InGuardedPage) nil).
Proof.
  intros P Q B Walk I Debug.
  eapply stage_then with (before:=nil) (after:=cons (Name InGuardedPage) nil);
    [exact (byte_translation _ _ d v P B)|].
  intros t rest (->&R). destruct R as [k K].
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
    [exact (translate_any_size 1 _ _ _ Walk Debug)|].
  intros s m (->&a&H&->).
  eapply stage_after_reads;[exact (K _ _ Q (proj1 H))|].
  apply Stop. split;[reflexivity|]. apply store_response. exact (I a H).
Qed.
Print Assumptions stage_after_reads.
Print Assumptions write_octet.
