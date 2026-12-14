(* Restrict a Buri sexec derivation only at environmental answers.
   Other events, including unexpected ones, face no extra restriction.
   The instruction proof must establish that they cannot be issued. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes SailLegal DecimalMust DecimalRuns.
From stdpp.bitvector Require Import definitions.
Import Defs.
Open Scope Z.

Definition ram_answer {T} (oc:@Interface.outcome (fun _ : Type => exception) T)
    (m next:memory) : T -> Prop :=
  match oc in @Interface.outcome _ R return R -> Prop with
  | Interface.MemRead n r => fun answer =>
      match answer with
      | inl (w,_) => next = m /\ load (N.to_nat n) m
          (uint (Interface.ReadReq.pa r : mword 56)) = bv_unsigned w
      | inr _ => False
      end
  | Interface.MemWrite n r => fun answer =>
      match answer with
      | inl _ => next = store (N.to_nat n) m
          (uint (Interface.WriteReq.pa r : mword 56)) (bv_unsigned (Interface.WriteReq.value r))
      | inr _ => False
      end
  | _ => fun _ => True
  end.

Inductive replies {A} : forall rs (op:Mon A) t v, sexec rs op t v -> memory -> memory -> Prop :=
| AtReturn rs x m : replies rs (Interface.Ret x) rs x (SRet rs x) m m
| Lookup rs T (r:register T) ak k t x run m out :
    replies rs (k (register_lookup r rs)) t x run m out ->
    replies rs _ t x (SRead rs T r ak k t x run) m out
| Assign rs T (r:register T) ak val k t x run m out :
    replies (register_set r val rs) (k tt) t x run m out ->
    replies rs _ t x (SWrite rs T r ak val k t x run) m out
| Select rs ty k v t x run m out :
    choose_prop ty v -> replies rs (k v) t x run m out ->
    replies rs _ t x (SChoose rs ty k v t x run) m out
| Reply rs T oc v k t x other run m next out :
    ram_answer oc m next v -> replies rs (k v) t x run next out ->
    replies rs _ t x (SOther rs T oc v k t x other run) m out.

Theorem replies_complete A rs (op:Mon A) t v (run:sexec rs op t v) m out post :
  replies rs op t v run m out -> must op rs m post ->
  ram_run rs m op t out v /\ post t out v.
Proof.
  intros Env M. assert (R:ram_run rs m op t out v).
  { induction Env;cbn [must response] in M.
    - constructor.
    - apply Get. now apply IHEnv.
    - apply Put. now apply IHEnv.
    - eapply Pick;[exact H|]. apply IHEnv. exact (proj2 M v H).
    - destruct oc;cbn [ram_answer] in H;cbn [response] in M;
        try discriminate other;try contradiction.
      + destruct v as [[w b]|err];[|contradiction].
        destruct H as (->&W). eapply ReadRAM;[exact W|].
        apply IHEnv. exact (proj2 M w b W).
      + destruct v as [b|err];[|contradiction]. rewrite H in IHEnv.
        eapply WriteRAM with (b:=b). apply IHEnv. exact (M b). }
  exact (conj R (must_all _ _ _ _ _ _ _ _ R M)).
Qed.
Print Assumptions replies_complete.

Lemma replies_witness A rs m (op:Mon A) t out v :
  ram_run rs m op t out v -> exists run:sexec rs op t v, replies rs op t v run m out.
Proof.
  intro R. induction R;try destruct IHR as (run&E).
  - eexists. constructor.
  - eexists. apply Lookup. exact E.
  - eexists. apply Assign. exact E.
  - eexists. eapply Select;[exact H|exact E].
  - eexists. eapply Reply with (v:=inl (w,b)) (next:=m) (other:=eq_refl);
      [exact (conj eq_refl H)|exact E].
  - eexists. eapply Reply with (v:=inl b) (other:=eq_refl);[reflexivity|exact E].
Qed.
Print Assumptions replies_witness.

Definition answered {A} rs m (op:Mon A) t out v :=
  exists run:sexec rs op t v, replies rs op t v run m out.

Theorem answered_all A rs m (op:Mon A) post :
  must op rs m post ->
  (exists t out v, answered rs m op t out v) /\
  forall t out v, answered rs m op t out v -> post t out v.
Proof.
  intro M. split.
  - destruct (must_inhabited A op rs m post M) as (t&out&v&R).
    exists t,out,v. exact (replies_witness A rs m op t out v R).
  - intros t out v (run&Env).
    exact (proj2 (replies_complete A rs op t v run m out post Env M)).
Qed.
Print Assumptions answered_all.
