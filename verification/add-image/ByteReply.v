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

Inductive stores_byte (ram out:memory) p d (v:mword 8) : Mon unit -> Prop :=
| StoreByte a (r:Interface.WriteReq.t 1%N) k :
    byte_address p a ->
    Interface.WriteReq.pa r = physical a ->
    Interface.WriteReq.va r = Some p ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    Interface.WriteReq.value r = v ->
    out = replace_byte ram (uint (Interface.WriteReq.pa r : mword 56)) (uint (Interface.WriteReq.value r : mword 8)) ->
    (forall b, k (inl b) = returnM tt) ->
    (forall e, k (inr e) = byte_result a d (CreatePhysMemRetStatus e)) ->
    stores_byte ram out p d v (Interface.Next (Interface.MemWrite 1%N r) k).

Lemma store_possible rs ram out p d v m :
  stores_byte ram out p d v m -> sexec rs m rs tt.
Proof.
  intros H. destruct H as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  eapply SOther with (v:=inl None);[reflexivity|]. rewrite Reply. constructor.
Qed.

Lemma store_response ram p a d v :
  byte_address p a ->
  stores_byte ram (replace_byte ram (uint p) (uint v)) p d v (deliver_byte a d v).
Proof.
  intro B. pose proof (deliver_byte_event a d v (proj1 (proj1 (proj2 B)))) as H. generalize dependent (deliver_byte a d v). intros m Req. destruct Req
    as [r k P V K W T G Reply Err].
  eapply StoreByte;[exact B|exact P|rewrite V,(proj1 B);reflexivity|exact K|
    exact T|exact G|exact W|rewrite P,W,(proj2 (proj2 B));reflexivity|exact Reply|exact Err].
Qed.
Print Assumptions store_possible.
Print Assumptions store_response.
