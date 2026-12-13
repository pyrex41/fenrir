(* Read the actual mapped bytes. The reply must encode the word in the
   physical backing store, even when VA and PA differ. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailPrefix SailPosted SailTranslate
  SailReceive SailCommit SailStage.
Import Defs.
Open Scope Z.
Require Import SailArithmetic SailReply SailReadOnly.

(* A read leaves RAM unchanged. Quantify over every successful reply
   carrying the physical bytes, including any permitted metadata. *)
Inductive read_step {A} (ram:memory) mapping p a d (v:mword 64)
    (Q:regstate -> Mon A -> Prop) (rs:regstate) : Mon A -> Prop :=
| ReadBytes (r:Interface.ReadReq.t 8%N) k :
    readable mapping p a ->
    Interface.ReadReq.pa r = physical a ->
    Interface.ReadReq.va r = Some p ->
    Interface.ReadReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.ReadReq.translation r = None ->
    Interface.ReadReq.tag r = false ->
    load 8 ram (uint (physical a)) = uint v ->
    (forall (w:mword 64) b, load 8 ram (uint (physical a)) = uint w ->
       Q rs (k (inl (w,b)))) ->
    read_step ram mapping p a d v Q rs (Interface.Next (Interface.MemRead 8%N r) k).

Lemma read_continue A ram mapping p a d v (Q:regstate -> Mon A -> Prop) rs m k :
  requested a d m -> readable mapping p a ->
  load 8 (view mapping ram) (uint p) = uint v ->
  Q rs (k v) -> read_step ram mapping p a d v Q rs (m >>= k).
Proof.
  intros Req R L Post. pose proof (proj1 (answer _ _ _ _ _ _ _ rs Req R L)) as Bytes.
  destruct Req as [r h P V K T G Reply Err].
  eapply ReadBytes;[exact R|exact P|rewrite V,(proj1 (proj2 (proj1 R))); reflexivity|
    exact K|exact T|exact G|exact Bytes|].
  intros w b W. assert (w=v) as E.
  { apply stdpp.bitvector.definitions.bv_eq. rewrite Bytes,!word_unsigned in W. symmetry. exact W. }
  subst w. rewrite Reply. exact Post.
Qed.

Lemma read_inhabited A ram mapping p a d v Q rs (m:Mon A) s y :
  read_step ram mapping p a d v Q rs m ->
  (forall rest, Q rs rest -> sexec rs rest s y) -> sexec rs m s y.
Proof.
  intros H Post. destruct H as [r k R P V K T G L All].
  eapply SOther with (v:=inl (v,None)); [reflexivity|]. apply Post,All,L.
Qed.
Print Assumptions read_continue.
Print Assumptions read_inhabited.

Lemma read_after_translation A ram mapping p a d v (Q:regstate -> Mon A -> Prop) rs m k :
  reaches rs (fetch_word a d) m -> readable mapping p a ->
  load 8 (view mapping ram) (uint p) = uint v ->
  Q rs (k v) ->
  stage (read_step ram mapping p a d v Q) rs (m >>= k) nil.
Proof.
  intros H R L Post. eapply stage_tail;[exact H|].
  apply read_continue;[apply read_event; exact (proj2 R)|exact R|exact L|exact Post].
Qed.
Print Assumptions read_after_translation.
