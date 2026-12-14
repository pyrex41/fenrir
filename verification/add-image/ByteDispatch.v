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
Definition byte_result a d (s:PhysMemRetStatus) : M unit :=
  if IsFault__2 s then HandleExternalWriteAbort s a 1 d else returnM tt.

Definition deliver_byte a d (v:mword 8) : M unit :=
  PhysMemWrite a 1 d None v >>= byte_result a d.

Inductive posted_byte a d (v:mword 8) : Mon unit -> Prop :=
| PostByte (r:Interface.WriteReq.t 1%N) k :
    Interface.WriteReq.pa r = physical a ->
    Interface.WriteReq.va r = Some (AddressDescriptor_vaddress a) ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.value r = v ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    (forall b, k (inl b) = returnM tt) ->
    (forall e, k (inr e) = byte_result a d (CreatePhysMemRetStatus e)) ->
    posted_byte a d v (Interface.Next (Interface.MemWrite 1%N r) k).

Lemma deliver_byte_event a d v : ordinary_ram a -> posted_byte a d v (deliver_byte a d v).
Proof.
  intro A. unfold deliver_byte,PhysMemWrite. cbv zeta. unfold ordinary_ram,physical in A.
  rewrite A. apply PostByte; intros; reflexivity.
Qed.
Print Assumptions deliver_byte_event.
Definition store_octet p d (v:mword 8) := AArch64_MemSingle_set__1 p 1 d true false v.
Lemma store_dispatch rs p d (v:mword 8) :
  AccessDescriptor_acctype d = AccessType_GPR ->
  IsAligned__1 p 1 = true ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false ->
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) ->
  reaches rs (store_octet p d v) (Mem_set p 1 d v).
Proof.
  intros D A L E. unfold Mem_set,Mem_set__2. cbv zeta iota. rewrite A,D.
  eapply reaches_bind; [apply undef_constraint|]. intros c _.
  eapply reaches_bind; [apply undef_flag|]. intros f _.
  eapply reaches_bind with (P:=fun b => b = false); [apply Returns;reflexivity|]. intros a ->.
  eapply reaches_bind; [exact E|]. intros b ->.
  apply Consult. rewrite L. apply Here.
Qed.
Inductive translates_store p d v : Mon unit -> Prop :=
| TranslateStore k :
    (forall a rs, quiet rs -> IsFault a = false ->
       reaches rs (deliver_byte a d v) (k a)) ->
    translates_store p d v (AArch64_TranslateAddress p d true 1 >>= k).

Lemma byte_translation rs p d v :
  plain rs -> IsAligned__1 p 1 = true ->
  stage (fun t m => t = rs /\ translates_store p d v m) rs (store_octet p d v) nil.
Proof.
  intros (L&M) A. unfold store_octet,AArch64_MemSingle_set__1.
  apply Inspect. rewrite L. cbv iota beta zeta. rewrite A.
  apply Inspect. rewrite M.
  apply Stop. split; [reflexivity|]. apply TranslateStore.
  intros a t (T&Tag&S) F.
  rewrite F. apply Consult. rewrite T. apply Consult. rewrite Tag.
  apply Consult. rewrite S.
  eapply reaches_bind; [apply any_status|]. intros ? _.
  eapply reaches_bind; [apply undef_flag|]. intros ? _.
  (* For an aligned, unpaired byte all three atomicity cases agree. *)
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; [apply Here|].
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; apply Here.
Qed.
Print Assumptions store_dispatch.
Print Assumptions byte_translation.
