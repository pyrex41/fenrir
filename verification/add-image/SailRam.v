(* Three RAM writes, one address mapping. The report can be read through
   the original virtual view even when the physical pages differ. *)
Require Import Link Image Application FrameBytes SailBacking.
Open Scope Z_scope.

Definition backed mapping p := covers mapping p (mapping p).
Definition report_map mapping l :=
  backed mapping (spill l) /\ backed mapping (spill l + 8) /\ backed mapping slot.
Definition place (mapping:Z -> Z) ram p v := store 8 ram (mapping p) v.
Definition updated mapping l ram :=
  place mapping (place mapping (place mapping ram (spill l) 1)
     (spill l+8) caller) slot message.

Lemma same_store n m m' p v :
  (forall q, m q = m' q) -> forall q, store n m p v q = store n m' p v q.
Proof.
  revert m m' p v. induction n;intros m m' p v E q; [apply E|].
  cbn [store]. apply IHn. intro r. unfold replace_byte. now rewrite E.
Qed.

Lemma same_load n m m' p :
  (forall q, m q = m' q) -> load n m p = load n m' p.
Proof.
  intro H. revert p. induction n;intro p; [reflexivity|].
  cbn [load]. now rewrite H,IHn.
Qed.

Lemma updated_view mapping l ram :
  report_map mapping l -> forall q,
  view mapping (updated mapping l ram) q = reporter_bytes l (view mapping ram) q.
Proof.
  intros (A&B&C) q. unfold updated,place,reporter_bytes.
  rewrite (mapped_store _ _ _ _ _ C). apply same_store. intro r.
  rewrite (mapped_store _ _ _ _ _ B). apply same_store. now apply mapped_store.
Qed.

Theorem restored_words mapping l x y ram :
  valid l x y -> report_map mapping l ->
  let after := view mapping (updated mapping l ram) in
  load 8 after (spill l) = 1 /\ load 8 after (spill l+8) = caller /\
  load 8 after slot = message /\
  (forall q, (q < spill l \/ spill l + 16 <= q) -> (q < slot \/ slot + 8 <= q) ->
     after q = view mapping ram q).
Proof.
  intros L M after. pose proof (updated_view _ _ ram M) as E.
  destruct (report_frame _ _ _ (view mapping ram) L) as (_&_&_&A&B&C&U&_).
  unfold after. rewrite !(same_load 8 _ _ _ E). repeat split;try assumption.
  intros q Outside Site. rewrite E. exact (U q Outside Site).
Qed.

Lemma flat_word p : 0 <= p -> p+8 <= 2^56 -> p mod 8 = 0 -> backed (fun q => q) p.
Proof. intros L H A. unfold backed,covers. repeat split; auto. Qed.

Lemma shifted_word p :
  0 <= p -> p+8+4096 <= 2^56 -> p mod 8 = 0 -> backed (fun q => q+4096) p.
Proof.
  intros L H A. unfold backed,covers. rewrite Zplus_mod,A. repeat split;try lia.
Qed.

Lemma alias_rejected mapping p q :
  (q < p \/ p+8 <= q) -> mapping q = mapping p -> ~ backed mapping p.
Proof.
  intros Outside Same (_&_&_&_&No). specialize (No q Outside). lia.
Qed.
Print Assumptions same_store.
Print Assumptions same_load.
Print Assumptions updated_view.
Print Assumptions restored_words.
Print Assumptions flat_word.
Print Assumptions shifted_word.
Print Assumptions alias_rejected.
