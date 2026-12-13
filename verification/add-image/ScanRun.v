Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailPrefix SailPosted SailTranslate
  SailReceive SailCommit SailStage.
Import Defs.
Open Scope Z.
Require Import SailArithmetic SailReply SailReadOnly.
Require Import SailLegal ScanReply.

(* The allowed inputs for a single-byte reader. Register actions are
   unconstrained here. The stage proof fixes their exact order. *)
Inductive byte_run {A} (ram:memory) : regstate -> Mon A -> regstate -> A -> Prop :=
| BRet rs x : byte_run ram rs (Interface.Ret x) rs x
| BGet rs T (r:register T) ak k last x :
    byte_run ram rs (k (register_lookup r rs)) last x ->
    byte_run ram rs (Interface.Next (Interface.RegRead r ak) k) last x
| BPut rs T (r:register T) ak v k last x :
    byte_run ram (register_set r v rs) (k tt) last x ->
    byte_run ram rs (Interface.Next (Interface.RegWrite r ak v) k) last x
| BChoice rs ty k v last x :
    choose_prop ty v -> byte_run ram rs (k v) last x ->
    byte_run ram rs (Interface.Next (Interface.Choose ty) k) last x
| BRead rs (r:Interface.ReadReq.t 1%N) k (v:mword 8) b last x :
    ram (uint (Interface.ReadReq.pa r)) = uint v ->
    byte_run ram rs (k (inl (v,b))) last x ->
    byte_run ram rs (Interface.Next (Interface.MemRead 1%N r) k) last x.

Lemma byte_run_model A ram rs (m:Mon A) last x :
  byte_run ram rs m last x -> sexec rs m last x.
Proof.
  intro H. induction H;[constructor|now apply SRead|now apply SWrite|eapply SChoose;eassumption|].
  eapply SOther;[reflexivity|eassumption].
Qed.

Definition byte_inv {A} (ram:memory) rs (m:Mon A) last x :=
  match m with
  | Interface.Ret y => last = rs /\ x = y
  | Interface.Next oc k =>
      match oc in @Interface.outcome _ T return (T -> Mon A) -> Prop with
      | Interface.RegRead r _ => fun k => byte_run ram rs (k (register_lookup r rs)) last x
      | Interface.RegWrite r _ v => fun k => byte_run ram (register_set r v rs) (k tt) last x
      | Interface.Choose ty => fun k => exists v, choose_prop ty v /\ byte_run ram rs (k v) last x
      | Interface.MemRead n r => fun k => exists (v:stdpp.bitvector.definitions.bv (8 * n)%N) b,
          ram (uint (Interface.ReadReq.pa r)) = stdpp.bitvector.definitions.bv_unsigned v /\ byte_run ram rs (k (inl (v,b))) last x
      | _ => fun _ => False
      end k
  end.

Lemma byte_invert A ram rs (m:Mon A) last x :
  byte_run ram rs m last x -> byte_inv ram rs m last x.
Proof. intros H. destruct H;cbn [byte_inv];eauto. exists v,b. split;[rewrite <- ScanReply.octet_unsigned|];assumption. Qed.

Lemma stage_result A ram rs (m:Mon A) P ws last x :
  stage P rs m ws ->
  (forall s rest, P s rest -> byte_run ram s rest last x) ->
  byte_run ram rs m last x.
Proof.
  intros H Post. induction H.
  - now apply Post.
  - now apply BGet.
  - now apply BPut.
  - match goal with E:ex _ |- _ => destruct E as [v V] end. eapply BChoice;eauto.
Qed.

Lemma stage_only A ram rs (m:Mon A) P ws last x :
  stage P rs m ws -> byte_run ram rs m last x ->
  exists s rest, P s rest /\ byte_run ram s rest last x.
Proof.
  intro H. induction H; intro Run;[eauto| | |];apply byte_invert in Run.
  - now apply IHstage.
  - now apply IHstage.
  - destruct Run as (v&Legal&T). eauto.
Qed.
Print Assumptions byte_run_model.
Print Assumptions byte_invert.
Print Assumptions stage_result.
Print Assumptions stage_only.
