(* Successful byte writes thread the actual request value and physical address into RAM. *)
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

From stdpp.bitvector Require Import definitions.
Definition apply_write {n} (r:Interface.WriteReq.t n) ram :=
  replace_byte ram (uint (Interface.WriteReq.pa r : mword 56)) (bv_unsigned (Interface.WriteReq.value r)).

Inductive output_run {A} : memory -> regstate -> Mon A -> memory -> regstate -> A -> Prop :=
| ORet ram rs x : output_run ram rs (Interface.Ret x) ram rs x
| OGet ram rs T (r:register T) ak k out last x :
    output_run ram rs (k (register_lookup r rs)) out last x ->
    output_run ram rs (Interface.Next (Interface.RegRead r ak) k) out last x
| OPut ram rs T (r:register T) ak v k out last x :
    output_run ram (register_set r v rs) (k tt) out last x ->
    output_run ram rs (Interface.Next (Interface.RegWrite r ak v) k) out last x
| OChoice ram rs ty k v out last x :
    choose_prop ty v -> output_run ram rs (k v) out last x ->
    output_run ram rs (Interface.Next (Interface.Choose ty) k) out last x
| OWrite ram rs (r:Interface.WriteReq.t 1%N) k b out last x :
    output_run (apply_write r ram) rs (k (inl b)) out last x ->
    output_run ram rs (Interface.Next (Interface.MemWrite 1%N r) k) out last x.

Lemma output_model A ram rs (m:Mon A) out last x :
  output_run ram rs m out last x -> sexec rs m last x.
Proof.
  intro H. induction H;[constructor|now apply SRead|now apply SWrite|eapply SChoose;eassumption|].
  eapply SOther;[reflexivity|eassumption].
Qed.

Definition output_inv {A} ram rs (m:Mon A) out last x :=
  match m with
  | Interface.Ret y => last = rs /\ x = y /\ out = ram
  | Interface.Next oc k =>
      match oc in @Interface.outcome _ T return (T -> Mon A) -> Prop with
      | Interface.RegRead r _ => fun k => output_run ram rs (k (register_lookup r rs)) out last x
      | Interface.RegWrite r _ v => fun k => output_run ram (register_set r v rs) (k tt) out last x
      | Interface.Choose ty => fun k => exists v, choose_prop ty v /\ output_run ram rs (k v) out last x
      | Interface.MemWrite n r => fun k => n = 1%N /\ exists b,
          output_run (apply_write r ram) rs (k (inl b)) out last x
      | _ => fun _ => False
      end k
  end.

Lemma output_invert A ram rs (m:Mon A) out last x :
  output_run ram rs m out last x -> output_inv ram rs m out last x.
Proof. intros H. destruct H;cbn [output_inv];eauto. Qed.
Lemma output_stage A ram rs (m:Mon A) P ws out last x :
  stage P rs m ws ->
  (forall s rest, P s rest -> output_run ram s rest out last x) ->
  output_run ram rs m out last x.
Proof.
  intros H Post. induction H.
  - now apply Post.
  - now apply OGet.
  - now apply OPut.
  - match goal with E:ex _ |- _ => destruct E as [v V] end. eapply OChoice;eauto.
Qed.

Lemma output_only A ram rs (m:Mon A) P ws out last x :
  stage P rs m ws -> output_run ram rs m out last x ->
  exists s rest, P s rest /\ output_run ram s rest out last x.
Proof.
  intro H. induction H; intro Run;[eauto| | |];apply output_invert in Run.
  - now apply IHstage.
  - now apply IHstage.
  - destruct Run as (v&Legal&T). eauto.
Qed.
Print Assumptions output_model.
Print Assumptions output_invert.
Print Assumptions output_stage.
Print Assumptions output_only.
