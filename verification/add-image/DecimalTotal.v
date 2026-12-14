(* Successful one-byte RAM writes. The store also updates the base register. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds.
Require Import SailStage SailOpening SailParameters SailFields SailNext
  SiteWalk ByteReply ByteWrite ScanReply StoreReturn OutputRun FrameBytes
  DecimalIssue ResultStore SailAlignmentCheck.
Import Defs.
Open Scope Z.
Require Import SailLegal.

(* Demonic interpretation of a register-only or successful byte-write tree.
   Every choice must be inhabited. Every successful memory response must
   terminate. The lists record the actual register and byte writes. *)
Inductive completes {A} (last:regstate) (out:memory) (result:A) :
    regstate -> memory -> Mon A -> list reg_name -> list (Z * Z) -> Prop :=
| Finished : completes last out result last out (Interface.Ret result) nil nil
| Read rs ram T (r:register T) ak k ws bs :
    completes last out result rs ram (k (register_lookup r rs)) ws bs ->
    completes last out result rs ram (Interface.Next (Interface.RegRead r ak) k) ws bs
| Changed rs ram T (r:register T) ak v k ws bs :
    completes last out result (register_set r v rs) ram (k tt) ws bs ->
    completes last out result rs ram (Interface.Next (Interface.RegWrite r ak v) k)
      (cons (Name r) ws) bs
| Chosen rs ram ty k ws bs :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> completes last out result rs ram (k v) ws bs) ->
    completes last out result rs ram (Interface.Next (Interface.Choose ty) k) ws bs
| Stored rs ram (r:Interface.WriteReq.t 1%N) k ws bs :
    (forall b, completes last out result rs (apply_write r ram) (k (inl b)) ws bs) ->
    completes last out result rs ram (Interface.Next (Interface.MemWrite 1%N r) k) ws
      (cons (uint (Interface.WriteReq.pa r : mword 56),
             stdpp.bitvector.definitions.bv_unsigned (Interface.WriteReq.value r)) bs).

Lemma completes_run A last out x rs ram (m:Mon A) ws bs :
  completes last out x rs ram m ws bs -> output_run ram rs m out last x.
Proof.
  intro H. induction H.
  - constructor.
  - now apply OGet.
  - now apply OPut.
  - match goal with E:ex _ |- _ => destruct E as [v V] end.
    eapply OChoice; eauto.
  - eapply OWrite with (b:=None). auto.
Qed.

Lemma completes_stage A last out x rs ram (m:Mon A) P before after bs :
  stage P rs m before ->
  (forall t rest, P t rest -> completes last out x t ram rest after bs) ->
  completes last out x rs ram m (List.app before after) bs.
Proof.
  intros S K. induction S.
  - now apply K.
  - now apply Read.
  - now apply Changed.
  - apply Chosen; auto.
Qed.
Print Assumptions completes_stage.
