(* Local ordinary-memory policy for a checked-add data word. Authorize
   the actual physical event, update physical bytes and answer it once.
   The translation step and the host implementation are separate. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailPrefix SailPosted SailTranslate.
Import Defs.
Open Scope Z.

Inductive writes l mapping (rs:regstate) (ram:memory) : Mon unit -> memory -> Prop :=
| Data (r:Interface.WriteReq.t 8%N) k (va:mword 64) :
    Interface.WriteReq.va r = Some va ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    word_ok l (uint va) (uint (Interface.WriteReq.value r : mword 64)) ->
    covers mapping (uint va) (uint (Interface.WriteReq.pa r : mword 56)) ->
    (forall b, k (inl b) = returnM tt) ->
    writes l mapping rs ram (Interface.Next (Interface.MemWrite 8%N r) k)
      (store 8 ram (uint (Interface.WriteReq.pa r : mword 56)) (uint (Interface.WriteReq.value r : mword 64)))
| Query T (r:register T) ak k out :
    writes l mapping rs ram (k (register_lookup r rs)) out ->
    writes l mapping rs ram (Interface.Next (Interface.RegRead r ak) k) out
| PickWrite ty k out :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> writes l mapping rs ram (k v) out) ->
    writes l mapping rs ram (Interface.Next (Interface.Choose ty) k) out.

Lemma writes_progress l mapping rs ram m out :
  writes l mapping rs ram m out -> sexec rs m rs tt.
Proof.
  intro H. induction H as [r k va V T G W M Reply| |ty k o [v C] All IH].
  - eapply SOther with (v:=inl None);[reflexivity|]. rewrite Reply. constructor.
  - now apply SRead.
  - eapply SChoose. exact (IH v C).
Qed.

Lemma prefix_write l mapping rs ram m goal out :
  reaches rs goal m -> writes l mapping rs ram goal out -> writes l mapping rs ram m out.
Proof. intros H W. induction H; [exact W|now apply Query|now apply PickWrite]. Qed.

Lemma commit_event l mapping rs ram a d v m :
  posted a d v m ->
  word_ok l (uint (AddressDescriptor_vaddress a)) (uint v) ->
  covers mapping (uint (AddressDescriptor_vaddress a)) (uint (physical a)) ->
  writes l mapping rs ram m (store 8 ram (uint (physical a)) (uint v)).
Proof.
  intros H W C. destruct H as [r k P V K B T G Reply Err].
  rewrite <- P,<- B. eapply Data; [exact V|exact T|exact G|now rewrite B|now rewrite P|exact Reply].
Qed.

Definition admissible mapping p a :=
  IsFault a = false /\ AddressDescriptor_vaddress a = p /\ ordinary_ram a /\
  covers mapping (uint p) (uint (physical a)).

Definition committed l mapping rs ram (p v:mword 64) m a :=
  let pa := uint (physical a) in let out := store 8 ram pa (uint v) in
  writes l mapping rs ram m out /\ sexec rs m rs tt /\
  load 8 out pa = uint v /\
  (forall q, q < pa \/ pa+8 <= q -> out q = ram q) /\
  (forall q, view mapping out q = store 8 (view mapping ram) (uint p) (uint v) q).

Lemma finish_word l mapping rs ram p d v a m :
  word_ok l (uint p) (uint v) -> admissible mapping p a ->
  reaches rs (deliver a d v) m -> committed l mapping rs ram p v m a.
Proof.
  intros W (F&V&R&C) H.
  assert (E:writes l mapping rs ram m (store 8 ram (uint (physical a)) (uint v))).
  { eapply prefix_write;[exact H|]. eapply commit_event; [exact (deliver_event a d v R)|now rewrite V|now rewrite V]. }
  split; [exact E|]. split; [exact (writes_progress _ _ _ _ _ _ E)|].
  split; [apply readback;exact (proj1 (proj2 (proj2 (proj2 W))))|].
  split; [intros q Q;apply unchanged;exact Q|now apply mapped_store].
Qed.
Print Assumptions writes_progress.
Print Assumptions prefix_write.
Print Assumptions commit_event.
Print Assumptions finish_word.
