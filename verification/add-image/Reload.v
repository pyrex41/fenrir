(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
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
Require Import ReadWord SailOpening.
Inductive observation :=
| RegisterChange (r:reg_name)
| ReadValue (p v:mword 64).

(* The RAM is immutable throughout. Every successful reply carrying its
   bytes must reach the shared postcondition with this exact trace. *)
Inductive reload {A} ram d (final:regstate) (value:A) :
    regstate -> Mon A -> list observation -> Prop :=
| DoneLoad : reload ram d final value final (returnM value) nil
| InspectLoad rs T (r:register T) ak k es :
    reload ram d final value rs (k (register_lookup r rs)) es ->
    reload ram d final value rs (Interface.Next (Interface.RegRead r ak) k) es
| ChangeLoad rs T (r:register T) ak x k es :
    reload ram d final value (register_set r x rs) (k tt) es ->
    reload ram d final value rs (Interface.Next (Interface.RegWrite r ak x) k)
      (cons (RegisterChange (Name r)) es)
| ChooseLoad rs ty k es :
    (exists x, choose_prop ty x) ->
    (forall x, choose_prop ty x -> reload ram d final value rs (k x) es) ->
    reload ram d final value rs (Interface.Next (Interface.Choose ty) k) es
| LoadBytes rs p a v (r:Interface.ReadReq.t 8%N) k es :
    good_address p a -> readable (fun q => q) p a ->
    Interface.ReadReq.pa r = physical a ->
    Interface.ReadReq.va r = Some p ->
    Interface.ReadReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.ReadReq.translation r = None ->
    Interface.ReadReq.tag r = false ->
    load 8 ram (uint (physical a)) = uint (v:mword 64) ->
    (forall (w:mword 64) b, load 8 ram (uint (physical a)) = uint w ->
      reload ram d final value rs (k (inl (w,b))) es) ->
    reload ram d final value rs (Interface.Next (Interface.MemRead 8%N r) k)
      (cons (ReadValue p v) es).

Lemma reload_bind A B ram d s v rs (m:Mon A) es (k:A -> Mon B) t w suffix :
  reload ram d s v rs m es -> reload ram d t w s (k v) suffix ->
  reload ram d t w rs (m >>= k) (List.app es suffix).
Proof.
  intros H K. induction H; [exact K|now apply InspectLoad|now apply ChangeLoad|
    apply ChooseLoad;assumption|eapply LoadBytes; eassumption].
Qed.

Lemma reload_run A ram d s v rs (m:Mon A) es :
  reload ram d s v rs m es -> sexec rs m s v.
Proof.
  intro H. induction H.
  - constructor.
  - now apply SRead.
  - now apply SWrite.
  - match goal with E:ex _ |- _ => destruct E as [x X] end. eapply SChoose. eauto.
  - eapply SOther with (v:=inl (v0,None));[reflexivity|auto].
Qed.
Print Assumptions reload_bind.
Print Assumptions reload_run.

Lemma reload_stage A ram d s v rs (m:Mon A) P ws suffix :
  stage P rs m ws ->
  (forall t rest, P t rest -> reload ram d s v t rest suffix) ->
  reload ram d s v rs m (List.app (List.map RegisterChange ws) suffix).
Proof.
  intros H K. induction H; [now apply K|now apply InspectLoad|now apply ChangeLoad|
    apply ChooseLoad; assumption].
Qed.

Definition read_trace p v :=
  cons (RegisterChange (Name InGuardedPage)) (cons (ReadValue p v) nil).

Lemma reload_word rs ram p d v :
  stage (loaded_word rs ram p d v) rs (single_read p d)
    (cons (Name InGuardedPage) nil) ->
  reload ram d (clear_guard rs) v rs (single_read p d) (read_trace p v).
Proof.
  intro S. eapply reload_stage with (ws:=cons (Name InGuardedPage) nil) (suffix:=cons (ReadValue p v) nil);[exact S|].
  intros s m (->&a&G&H).
  destruct H as [r k R P V K T Tag Bytes All].
  eapply LoadBytes;[exact G|exact R|exact P|exact V|exact K|exact T|exact Tag|exact Bytes|].
  intros w b L. eapply reload_stage with (ws:=nil) (suffix:=nil);[exact (All w b L)|].
  intros t z (->&->). apply DoneLoad.
Qed.

Lemma reload_reaches A ram d s v rs (m goal:Mon A) es :
  reaches rs goal m -> reload ram d s v rs goal es -> reload ram d s v rs m es.
Proof.
  intros H K. induction H;[exact K|now apply InspectLoad|apply ChooseLoad;assumption].
Qed.
Print Assumptions reload_word.
Print Assumptions reload_reaches.

Lemma reload_resume4 A B C D E ram d s v rs (m:Mon A) es
    (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) (i:D -> Mon E) t w suffix :
  reload ram d s v rs m es ->
  reload ram d t w s (f v >>= g >>= h >>= i) suffix ->
  reload ram d t w rs (m >>= f >>= g >>= h >>= i) (List.app es suffix).
Proof.
  intros H K. induction H; [exact K|now apply InspectLoad|now apply ChangeLoad|
    apply ChooseLoad;assumption|eapply LoadBytes; eassumption].
Qed.
Print Assumptions reload_resume4.
