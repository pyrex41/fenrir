(* From the four-byte store to all successful replies in ordinary RAM. *)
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
Definition four_result a d (s:PhysMemRetStatus) : M unit :=
  if IsFault__2 s then HandleExternalWriteAbort s a 4 d else returnM tt.

Definition deliver_four a d (v:mword 32) : M unit :=
  PhysMemWrite a 4 d None v >>= four_result a d.

Inductive posted_four a d (v:mword 32) : Mon unit -> Prop :=
| PostFour (r:Interface.WriteReq.t 4%N) k :
    Interface.WriteReq.pa r = physical a ->
    Interface.WriteReq.va r = Some (AddressDescriptor_vaddress a) ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.value r = v ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    (forall b, k (inl b) = returnM tt) ->
    (forall e, k (inr e) = four_result a d (CreatePhysMemRetStatus e)) ->
    posted_four a d v (Interface.Next (Interface.MemWrite 4%N r) k).

Lemma deliver_four_event a d v : data_ram a -> posted_four a d v (deliver_four a d v).
Proof.
  intros (A&G). unfold deliver_four,PhysMemWrite. cbv zeta. unfold ordinary_ram,physical in A,G.
  rewrite A,G. apply PostFour; intros; reflexivity.
Qed.
Print Assumptions deliver_four_event.
Definition store_four p d (v:mword 32) := AArch64_MemSingle_set__1 p 4 d true false v.
Lemma store_dispatch rs p d (v:mword 32) :
  AccessDescriptor_acctype d = AccessType_GPR ->
  IsAligned__1 p 4 = true ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false ->
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) ->
  reaches rs (store_four p d v) (Mem_set p 4 d v).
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
       reaches rs (deliver_four a d v) (k a)) ->
    translates_store p d v (AArch64_TranslateAddress p d true 4 >>= k).

Lemma four_translation rs p d v :
  plain rs -> IsAligned__1 p 4 = true ->
  stage (fun t m => t = rs /\ translates_store p d v m) rs (store_four p d v) nil.
Proof.
  intros (L&M) A. unfold store_four,AArch64_MemSingle_set__1.
  apply Inspect. rewrite L. cbv iota beta zeta. rewrite A.
  apply Inspect. rewrite M.
  apply Stop. split; [reflexivity|]. apply TranslateStore.
  intros a t (T&Tag&S) F.
  rewrite F. apply Consult. rewrite T. apply Consult. rewrite Tag.
  apply Consult. rewrite S.
  eapply reaches_bind; [apply any_status|]. intros ? _.
  eapply reaches_bind; [apply undef_flag|]. intros ? _.
  (* For an aligned, unpaired four-byte write all three atomicity cases agree. *)
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; [apply Here|].
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; apply Here.
Qed.
Print Assumptions store_dispatch.
Print Assumptions four_translation.
Require Import ScanRead ByteWrite.
Inductive stores_four (ram out:memory) p d (v:mword 32) : Mon unit -> Prop :=
| StoreFour a (r:Interface.WriteReq.t 4%N) k :
    byte_address p a ->
    Interface.WriteReq.pa r = physical a ->
    Interface.WriteReq.va r = Some p ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    Interface.WriteReq.value r = v ->
    out = store 4 ram (uint (Interface.WriteReq.pa r : mword 56)) (uint (Interface.WriteReq.value r : mword 32)) ->
    (forall b, k (inl b) = returnM tt) ->
    (forall e, k (inr e) = four_result a d (CreatePhysMemRetStatus e)) ->
    stores_four ram out p d v (Interface.Next (Interface.MemWrite 4%N r) k).

Lemma store_possible rs ram out p d v m :
  stores_four ram out p d v m -> sexec rs m rs tt.
Proof.
  intros H. destruct H as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  eapply SOther with (v:=inl None);[reflexivity|]. rewrite Reply. constructor.
Qed.

Lemma store_response ram p a d v :
  byte_address p a ->
  stores_four ram (store 4 ram (uint p) (uint v)) p d v (deliver_four a d v).
Proof.
  intro B. pose proof (deliver_four_event a d v (proj1 (proj2 B))) as H. generalize dependent (deliver_four a d v). intros m Req. destruct Req
    as [r k P V K W T G Reply Err].
  eapply StoreFour;[exact B|exact P|rewrite V,(proj1 B);reflexivity|exact K|
    exact T|exact G|exact W|rewrite P,W,(proj2 (proj2 B));reflexivity|exact Reply|exact Err].
Qed.
Print Assumptions store_possible.
Print Assumptions store_response.
Definition stored_four rs ram p d v s m :=
  s = clear_guard rs /\ stores_four ram (store 4 ram (uint p) (uint (v:mword 32))) p d v m.

Lemma write_four rs ram p d (v:mword 32) :
  plain rs -> quiet (clear_guard rs) -> IsAligned__1 p 4 = true ->
  walk_for MemOp_STORE rs p d -> octet_identity p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 4) ->
  stage (stored_four rs ram p d v) rs (store_four p d v)
    (cons (Name InGuardedPage) nil).
Proof.
  intros P Q B Walk I Debug.
  eapply stage_then with (before:=nil) (after:=cons (Name InGuardedPage) nil);
    [exact (four_translation _ _ d v P B)|].
  intros t rest (->&R). destruct R as [k K].
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
    [exact (translate_any_size 4 _ _ _ Walk Debug)|].
  intros s m (->&a&H&->).
  eapply stage_after_reads;[exact (K _ _ Q (proj1 H))|].
  apply Stop. split;[reflexivity|]. apply store_response. exact (I a H).
Qed.
Print Assumptions write_four.
