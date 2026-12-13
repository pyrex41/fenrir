(* Combine word theorems at the continuation of each decoded reporter
   instruction. Runs require actual translation witnesses. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds BuriArm.BuriArmPC.
Require Import SailNext SailRetry SailCall SailTrap SailReporter SailSpill SailTransfer
  SailStage SailAccess SailDescriptor SailReadOnly SailPrefix SailSingle SailFirst
  SailIssue SailStackRequests SailStore SailCommit SailTranslate SailReceive SailReply SailWordStep.
Import Defs.
Open Scope Z.
Require Import SailActions.
Require Import SailPosted SailFinish SailIssued SailSaveStage SailRam.

Require Import SailOpening SailPostState SailSequential.
(* Demonic interpretation of the existing successful ordinary RAM policy.
   Keep the exact effect order. A rejected write is outside this policy. *)
Inductive effect :=
| Changed (name:reg_name)
| Stored (va:mword 64) (pa:mword 56) (value:mword 64).

Inductive total {A} l mapping d (final:regstate) (out:memory) (result:A) :
  regstate -> memory -> Mon A -> list effect -> Prop :=
| Finished : total l mapping d final out result final out (Interface.Ret result) nil
| ReadReg rs ram T (r:register T) ak k es :
    total l mapping d final out result rs ram (k (register_lookup r rs)) es ->
    total l mapping d final out result rs ram (Interface.Next (Interface.RegRead r ak) k) es
| WriteReg rs ram T (r:register T) ak v k es :
    total l mapping d final out result (register_set r v rs) ram (k tt) es ->
    total l mapping d final out result rs ram (Interface.Next (Interface.RegWrite r ak v) k)
      (cons (Changed (Name r)) es)
| EveryChoice rs ram ty k es :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> total l mapping d final out result rs ram (k v) es) ->
    total l mapping d final out result rs ram (Interface.Next (Interface.Choose ty) k) es
| EveryWrite rs ram (r:Interface.WriteReq.t 8%N) k es (va:mword 64) :
    Interface.WriteReq.va r = Some va ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    word_ok l (uint va) (uint (Interface.WriteReq.value r : mword 64)) ->
    covers mapping (uint va) (uint (Interface.WriteReq.pa r : mword 56)) ->
    (forall b, total l mapping d final out result rs
       (store 8 ram (uint (Interface.WriteReq.pa r : mword 56)) (uint (Interface.WriteReq.value r : mword 64)))
       (k (inl b)) es) ->
    total l mapping d final out result rs ram (Interface.Next (Interface.MemWrite 8%N r) k)
      (cons (Stored va (Interface.WriteReq.pa r) (Interface.WriteReq.value r)) es).

Lemma total_run A l mapping d s out y rs ram (m:Mon A) es :
  total l mapping d s out y rs ram m es -> sexec rs m s y.
Proof.
  intro H. induction H.
  - constructor.
  - now apply SRead.
  - now apply SWrite.
  - match goal with E:ex _ |- _ => destruct E as [v V] end.
    eapply SChoose. eauto.
  - eapply SOther with (v:=inl None);[reflexivity|auto].
Qed.

Lemma total_bind A B l mapping d s out y rs ram (m:Mon A) es t mid x (k:A -> Mon B) suffix :
  total l mapping d t mid x rs ram m es ->
  total l mapping d s out y t mid (k x) suffix ->
  total l mapping d s out y rs ram (m >>= k) (List.app es suffix).
Proof.
  intros H K. induction H.
  - exact K.
  - now apply ReadReg.
  - now apply WriteReg.
  - apply EveryChoice;assumption.
  - eapply EveryWrite; eassumption.
Qed.
Print Assumptions total_bind.
Print Assumptions total_run.

Lemma total_stage A l mapping d s out y rs ram (m:Mon A) P ws suffix :
  stage P rs m ws ->
  (forall t rest, P t rest -> total l mapping d s out y t ram rest suffix) ->
  total l mapping d s out y rs ram m (List.app (List.map Changed ws) suffix).
Proof.
  intros H K. induction H.
  - now apply K.
  - now apply ReadReg.
  - now apply WriteReg.
  - apply EveryChoice;assumption.
Qed.

Lemma total_reaches A l mapping d s out y rs ram (m:Mon A) goal es :
  reaches rs goal m -> total l mapping d s out y rs ram goal es ->
  total l mapping d s out y rs ram m es.
Proof.
  intros H K. induction H.
  - exact K.
  - now apply ReadReg.
  - apply EveryChoice;assumption.
Qed.

Lemma total_resume3 A B C D l mapping d s out y rs ram (m:Mon A) es t mid x
    (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) suffix :
  total l mapping d t mid x rs ram m es ->
  total l mapping d s out y t mid (f x >>= g >>= h) suffix ->
  total l mapping d s out y rs ram (m >>= f >>= g >>= h) (List.app es suffix).
Proof.
  intros H K. induction H.
  - exact K.
  - now apply ReadReg.
  - now apply WriteReg.
  - apply EveryChoice;assumption.
  - eapply EveryWrite; eassumption.
Qed.

Lemma total_post l mapping rs ram a d v m p pa :
  posted a d v m -> AddressDescriptor_vaddress a = p -> physical a = pa ->
  word_ok l (uint p) (uint v) -> covers mapping (uint p) (uint pa) ->
  total l mapping d rs (store 8 ram (uint pa) (uint v)) tt rs ram m
    (cons (Stored p pa v) nil).
Proof.
  intros H <- <- W C. destruct H as [r k P V K B T G Reply Err].
  rewrite <- P,<- B. eapply EveryWrite; [exact V|exact K|exact T|exact G|now rewrite B|now rewrite P|].
  intro b. rewrite Reply. apply Finished.
Qed.
Print Assumptions total_post.
Print Assumptions total_stage.
Print Assumptions total_resume3.
