Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailPrefix SailPosted SailTranslate
  SailReceive SailCommit SailStage.
Import Defs.
Open Scope Z.
Require Import SailArithmetic SailReply SailReadOnly.
Require Import ScanReceive.
From stdpp.bitvector Require Import definitions.

(* No word alignment requirement. The physical byte must be the
   selected virtual byte and every successful reply must carry it. *)
Definition byte_address (p:mword 64) a :=
  AddressDescriptor_vaddress a = p /\ data_ram a /\ uint (physical a) = uint p.

Inductive byte_step {A} (ram:memory) p a d (v:mword 8)
    (Q:regstate -> Mon A -> Prop) (rs:regstate) : Mon A -> Prop :=
| ReadOctet (r:Interface.ReadReq.t 1%N) k :
    byte_address p a ->
    Interface.ReadReq.pa r = physical a ->
    Interface.ReadReq.va r = Some p ->
    Interface.ReadReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.ReadReq.translation r = None ->
    Interface.ReadReq.tag r = false ->
    ram (uint (physical a)) = uint v ->
    (forall (w:mword 8) b, ram (uint (physical a)) = uint w ->
       Q rs (k (inl (w,b)))) ->
    byte_step ram p a d v Q rs (Interface.Next (Interface.MemRead 1%N r) k).

Lemma octet_unsigned (x:mword 8) : uint x = bv_unsigned x.
Proof.
  unfold uint, MachineWord.MachineWord.word_to_N, get_word.
  rewrite Z2N.id; [reflexivity|]. apply (bv_unsigned_in_range 8 x).
Qed.

Lemma byte_continue A (ram:memory) p a d v (Q:regstate -> Mon A -> Prop) rs m k :
  octet_request a d m -> byte_address p a ->
  ram (uint p) = uint v -> Q rs (k v) ->
  byte_step ram p a d v Q rs (m >>= k).
Proof.
  intros Req R L Post. destruct Req as [r h P V K T G Reply Err].
  rewrite <- (proj2 (proj2 R)) in L.
  eapply ReadOctet;[exact R|exact P|rewrite V,(proj1 R); reflexivity|
    exact K|exact T|exact G|exact L|].
  intros w b W. assert (w=v) as E.
  { apply bv_eq. rewrite L,!octet_unsigned in W. symmetry. exact W. }
  subst w. rewrite Reply. exact Post.
Qed.

Lemma byte_inhabited A ram p a d v Q rs (m:Mon A) s y :
  byte_step ram p a d v Q rs m ->
  (forall rest, Q rs rest -> sexec rs rest s y) -> sexec rs m s y.
Proof.
  intros H Post. destruct H as [r k R P V K T G L All].
  eapply SOther with (v:=inl (v,None)); [reflexivity|]. apply Post,All,L.
Qed.
Print Assumptions octet_unsigned.
Print Assumptions byte_continue.
Print Assumptions byte_inhabited.
