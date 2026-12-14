(* Interpret the Sail tree directly, threading its own registers and a flat
   byte memory. The environment here supplies successful ordinary RAM
   replies only. Access permissions and mapping need separate witnesses.
   No fallback for failure, exceptions, or unmodeled requests. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes SailStage SailLegal SailArithmetic TotalEffects Reload.
From stdpp.bitvector Require Import definitions.
Import Defs.
Open Scope Z.

Definition response {T} (oc : @Interface.outcome (fun _ : Type => exception) T)
    rs (ram:memory) : (regstate -> memory -> T -> Prop) -> Prop :=
  match oc in @Interface.outcome _ R return (regstate -> memory -> R -> Prop) -> Prop with
  | Interface.RegRead r _ => fun k => k rs ram (register_lookup r rs)
  | Interface.RegWrite r _ v => fun k => k (register_set r v rs) ram tt
  | Interface.Choose ty => fun k =>
      (exists v, choose_prop ty v) /\ forall v, choose_prop ty v -> k rs ram v
  | Interface.MemRead n req => fun k =>
      let a := uint (Interface.ReadReq.pa req : mword 56) in
      let value := load (N.to_nat n) ram a in
      (exists w : bv (8*n), value = bv_unsigned w) /\
      forall w b, value = bv_unsigned w -> k rs ram (inl (w,b))
  | Interface.MemWrite n req => fun k =>
      let a := uint (Interface.WriteReq.pa req : mword 56) in
      let value := bv_unsigned (Interface.WriteReq.value req) in
      forall b, k rs (store (N.to_nat n) ram a value) (inl b)
  | _ => fun _ => False
  end.

Fixpoint must {A} (op:Mon A) rs ram (post:regstate -> memory -> A -> Prop) : Prop :=
  match op with
  | Interface.Ret v => post rs ram v
  | Interface.Next oc k => response oc rs ram (fun t out v => must (k v) t out post)
  end.

Lemma must_stage A rs (op:Mon A) ram P ws post :
  stage P rs op ws ->
  (forall t rest, P t rest -> must rest t ram post) ->
  must op rs ram post.
Proof.
  intros S K. induction S;cbn [must response].
  - now apply K.
  - assumption.
  - assumption.
  - split;assumption.
Qed.

Lemma must_store A l mapping d last out v rs ram (op:Mon A) es
    (post:regstate -> memory -> A -> Prop) :
  TotalEffects.total l mapping d last out v rs ram op es ->
  post last out v -> must op rs ram post.
Proof.
  intros H End. induction H;cbn [must response].
  - exact End.
  - assumption.
  - assumption.
  - split;assumption.
  - match goal with IH : forall b, must _ _ _ _ |- _ =>
      intro b; specialize (IH b); rewrite (word_unsigned (Interface.WriteReq.value r : mword 64)) in IH; try exact IH end.
Qed.

Lemma must_load A d last v rs ram (op:Mon A) es
    (post:regstate -> memory -> A -> Prop) :
  Reload.reload ram d last v rs op es ->
  post last ram v -> must op rs ram post.
Proof.
  intros H End. induction H;cbn [must response].
  - exact End.
  - assumption.
  - assumption.
  - split;assumption.
  - rewrite H1. split.
    + exists v0. exact (eq_trans H6 (word_unsigned v0)).
    + intros w b W. apply H8. exact (eq_trans W (eq_sym (word_unsigned w))).
Qed.

Print Assumptions must_stage.
Print Assumptions must_store.
Print Assumptions must_load.

(* A successful universal judgment has a witness in the upstream
   sequential semantics, including its register-file consistency law. *)
Lemma must_progress A (op:Mon A) rs ram (post:regstate -> memory -> A -> Prop) :
  must op rs ram post ->
  exists last out v, sexec rs op last v /\ post last out v.
Proof.
  revert rs ram. induction op as [v|T oc k IH]; intros rs ram H.
  - exists rs,ram,v. split;[constructor|exact H].
  - destruct oc;cbn [must response] in H;try contradiction.
    + destruct (IH _ _ _ H) as (last&out&v&Run&End).
      exists last,out,v. split;[now apply SRead|exact End].
    + destruct (IH _ _ _ H) as (last&out&v&Run&End).
      exists last,out,v. split;[now apply SWrite|exact End].
    + destruct H as ((w&W)&All).
      destruct (IH _ _ _ (All w None W)) as (last&out&v&Run&End).
      exists last,out,v. split;[eapply SOther;[reflexivity|exact Run]|exact End].
    + destruct (IH _ _ _ (H None)) as (last&out&v&Run&End).
      exists last,out,v. split;[eapply SOther;[reflexivity|exact Run]|exact End].
    + destruct H as ((w&W)&All).
      destruct (IH _ _ _ (All w W)) as (last&out&v&Run&End).
      exists last,out,v. split;[eapply SChoose;exact Run|exact End].
Qed.
Print Assumptions must_progress.
