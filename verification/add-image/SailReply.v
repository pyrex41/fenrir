(* Read the actual mapped bytes. The reply must encode the word in the
   physical backing store, even when VA and PA differ. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailPrefix SailPosted SailTranslate
  SailReceive SailCommit SailStage.
Import Defs.
Open Scope Z.

Lemma mapped_load n mapping ram va pa :
  (forall i, 0 <= i < Z.of_nat n -> mapping (va+i) = pa+i) ->
  load n (view mapping ram) va = load n ram pa.
Proof.
  revert va pa. induction n;intros va pa M;[reflexivity|].
  rewrite Nat2Z.inj_succ in M. cbn [load].
  pose proof (M 0 ltac:(lia)) as B. rewrite !Z.add_0_r in B.
  unfold view at 1. rewrite B. rewrite (IHn (va+1) (pa+1)); [reflexivity|].
  intros i I. replace (va+1+i) with (va+(1+i)) by lia. rewrite M by lia. lia.
Qed.

Definition readable mapping p a :=
  admissible mapping p a /\ data_ram a.

Lemma answer ram mapping p a d m (v:mword 64) rs :
  requested a d m -> readable mapping p a ->
  load 8 (view mapping ram) (uint p) = uint v ->
  load 8 ram (uint (physical a)) = uint v /\ sexec rs m rs v.
Proof.
  intros H ((F&V&A&_&_&_&C&O)&R) W.
  rewrite (mapped_load 8 _ _ _ _ C) in W.
  split; [exact W|]. destruct H as [r k P Q K T G Reply Err].
  eapply SOther with (v:=inl (v,None)); [reflexivity|].
  rewrite Reply. constructor.
Qed.

Lemma run_bind A B rs s t (m:Mon A) (k:A -> Mon B) x y :
  sexec rs m s x -> sexec s (k x) t y -> sexec rs (m >>= k) t y.
Proof.
  intros H E. induction H.
  - exact E.
  - apply SRead. now apply IHsexec.
  - apply SWrite. now apply IHsexec.
  - eapply SChoose. now apply IHsexec.
  - eapply SOther;[eassumption|]. now apply IHsexec.
Qed.

Lemma stage_run A rs P (m:Mon A) ws s v :
  stage P rs m ws ->
  (forall t rest, P t rest -> sexec t rest s v) ->
  sexec rs m s v.
Proof.
  intros H K. induction H as [| | |rs ty k ws [x X] All IH].
  - now apply K.
  - now apply SRead.
  - now apply SWrite.
  - eapply SChoose. exact (IH x X).
Qed.
Print Assumptions mapped_load.
Print Assumptions answer.
Print Assumptions run_bind.
Print Assumptions stage_run.
