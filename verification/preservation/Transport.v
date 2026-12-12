(* Relate the two literal bodies checked by ContractCert. The induction uses
   the same output list on both sides, including any high zero digits. *)
Require Import Machine CarryTerm Carry Derive.
Open Scope Z_scope.

Definition normalized_store :=
  Store [] [] ((carry_name, FUser carry_params lowered_body) ::
    map (fun p => (t (prim_name p), FPrim p)) all_prims).
Lemma standard p : installed normalized_store p.
Proof. destruct p; reflexivity. Qed.
Lemma original p : installed carry_store p.
Proof. destruct p; reflexivity. Qed.
Lemma norm_def : user normalized_store carry_name carry_params lowered_body.
Proof. reflexivity. Qed.
Lemma raw_def : user carry_store carry_name carry_params carry_body.
Proof. reflexivity. Qed.
Global Opaque normalized_store carry_store.

Section Agreement.
Variable P : profile.
Hypothesis S : stack_limit P = None.
Hypothesis H : heap_limit P = None.
Definition body_derivation xs ys c zs :=
  proves P normalized_store (combine carry_params [encoded xs;encoded ys;int c])
         lowered_body (encoded zs).
Definition related xs ys c zs :=
  call_carry P carry_store xs ys c zs /\ body_derivation xs ys c zs.

Lemma smaller xs ys c zs : body_derivation xs ys c zs ->
  call_carry P normalized_store xs ys c zs.
Proof.
  intro D. eapply enter; [exact norm_def|reflexivity|].
  exact (interpret _ _ _ _ _ S H D).
Qed.

Ltac compute_arg :=
  lazymatch goal with
  | |- proves _ _ _ (ECall _ [_]) _ =>
      eapply d1; [compute_arg|first [apply pair_ok|apply hd_ok|apply tl_ok];apply standard]
  | |- proves _ _ _ (ECall _ [_;_]) _ =>
      eapply d2; [compute_arg|compute_arg|
        first [apply nil_ok|apply not_nil_ok|apply eq_ok|apply cons_ok|
               apply plus_ok|apply minus_ok|apply gt_ok];apply standard]
  | |- proves _ _ _ (EIf _ _ _) _ =>
      first [solve [eapply d_if with (test:=true); [compute_arg|compute_arg]]|
             eapply d_if with (test:=false); [compute_arg|compute_arg]]
  | _ => apply d_val;reflexivity
  end.
Ltac norm := unfold body_derivation, lowered_body.
Ltac decide_case b := eapply d_if with (test:=b); [compute_arg|]; cbn iota.
Ltac yes := decide_case true.
Ltac no := decide_case false.
Ltac repeat_call D := eapply d3; [compute_arg|compute_arg|compute_arg|exact (smaller _ _ _ _ D)].

Lemma base c : 0 <= c <= 1 ->
  exists zs, digits zs /\ magnitude zs = c /\ related [] [] c zs.
Proof.
  intros C. assert (c = 0 \/ c = 1) as [-> | ->] by lia.
  - exists []. split; [constructor|]. split; [reflexivity|]. split.
    + unfold call_carry. eapply enter; [exact raw_def|reflexivity|]. unfold carry_body.
      eapply select_case; [exact S| |apply literal;reflexivity].
      eapply both; [exact S| |eapply both; [exact S| |]];
        (eapply call2; [exact S|apply literal;reflexivity|apply literal;reflexivity|
          first [apply nil_ok|apply eq_ok];apply original]).
    + norm. yes. compute_arg.
  - exists [1]. split; [repeat constructor;lia|]. split; [reflexivity|]. split.
    + unfold call_carry. eapply enter; [exact raw_def|reflexivity|]. unfold carry_body.
      eapply skip_case; [exact S| |].
      * eapply both; [exact S| |eapply both; [exact S| |]];
          (eapply call2; [exact S|apply literal;reflexivity|apply literal;reflexivity|
            first [apply nil_ok|apply eq_ok];apply original]).
      * eapply select_case; [exact S|eapply both; [exact S| |]|];
          (eapply call2; [exact S|apply literal;reflexivity|apply literal;reflexivity|
            first [apply nil_ok|apply cons_ok];apply original]).
    + norm. no. yes. compute_arg.
Qed.

Lemma pad_left y ys c zs :
  related [0] (y::ys) c zs -> related [] (y::ys) c zs.
Proof.
  intros [R D]. split.
  - exact (carry_left P carry_store S raw_def original _ _ _ _ R).
  - norm. no. no. yes. repeat_call D.
Qed.
Lemma pad_right x xs c zs :
  related (x::xs) [0] c zs -> related (x::xs) [] c zs.
Proof.
  intros [R D]. split.
  - exact (carry_right P carry_store S raw_def original _ _ _ _ R).
  - norm. no. no. no. yes. repeat_call D.
Qed.
Ltac sum_path E D :=
  norm; no; no; no; no; yes;
  eapply d_let; [compute_arg|];
  eapply d_if; [compute_arg|]; rewrite E; cbn iota;
  eapply d2; [compute_arg|repeat_call D|apply cons_ok;apply standard].

Lemma high x xs y ys c zs : 9 < x+(y+c) ->
  related xs ys 1 zs -> related (x::xs) (y::ys) c ((x+(y+c)-10)::zs).
Proof.
  intros G [R D]. split.
  - exact (carry_high P carry_store S raw_def original _ _ _ _ _ _ G R).
  - apply Z.gtb_lt in G. sum_path G D.
Qed.
Lemma low x xs y ys c zs : x+(y+c) <= 9 ->
  related xs ys 0 zs -> related (x::xs) (y::ys) c ((x+(y+c))::zs).
Proof.
  intros G [R D]. split.
  - exact (carry_low P carry_store S raw_def original _ _ _ _ _ _ G R).
  - assert (Z.gtb (x+(y+c)) 9 = false) as L by
      (apply Bool.not_true_is_false; rewrite Z.gtb_lt; lia).
    sum_path L D.
Qed.

Theorem carry_agrees xs ys c :
  digits xs -> digits ys -> 0 <= c <= 1 ->
  exists zs, digits zs /\ magnitude zs = magnitude xs + magnitude ys + c /\
             related xs ys c zs.
Proof.
  remember (rank xs ys) as n eqn:E.
  revert xs ys c E. induction n as [n IH] using lt_wf_ind.
  intros [|x xs] [|y ys] c E X Y C; subst n.
  - now apply base.
  - destruct (IH _ (left_pad y ys) _ _ c eq_refl ltac:(repeat constructor; lia) Y C)
      as [zs [Zs [M R]]].
    exists zs. split; [exact Zs|]. split; [exact M|now apply pad_left].
  - destruct (IH _ (right_pad x xs) _ _ c eq_refl X ltac:(repeat constructor; lia) C)
      as [zs [Zs [M R]]].
    exists zs. split; [exact Zs|]. split; [exact M|now apply pad_right].
  - inversion X; inversion Y; subst.
    specialize (IH _ (advance x y xs ys) xs ys).
    destruct (Z_lt_ge_dec 9 (x+(y+c))) as [G|G].
    + destruct (IH 1 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia))
        as [zs [Zs [M R]]].
      exists ((x+(y+c)-10)::zs). split; [constructor; [lia|exact Zs]|].
      split; [cbn [magnitude]; lia|now apply high].
    + destruct (IH 0 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia))
        as [zs [Zs [M R]]].
      exists ((x+(y+c))::zs). split; [constructor; [lia|exact Zs]|].
      split; [cbn [magnitude]; lia|apply low; [lia|exact R]].
Qed.
End Agreement.
Print Assumptions carry_agrees.

Definition silent_call P s xs ys c zs :=
  app_sem P (fun _ => False) Total (VPartial carry_name [])
    [encoded xs;encoded ys;int c] (fun initial => initial = s)
    (fun v final events => v = encoded zs /\ final = s /\ events = [])
    (fun _ _ _ => False).

(* The skeleton identifies the lowered body and its residual leaves.
   The independent derivation
   supplies the Total judgment. Both statements concern the same body. *)
Theorem checked_lowering P :
  stack_limit P = None -> heap_limit P = None ->
  (exists ps, check (program_with lowered_body) proposal =
      Accepted ((t "digit carry"), CTotal) [(t "shen.f-error")] ps
        (repeat (t "strict decrease") 5 ++ [t "unreachable for proper digits"])) /\
  forall xs ys c, digits xs -> digits ys -> 0 <= c <= 1 ->
    exists zs, digits zs /\ magnitude zs = magnitude xs + magnitude ys + c /\
      body_derivation P xs ys c zs /\
      silent_call P carry_store xs ys c zs /\
      silent_call P normalized_store xs ys c zs.
Proof.
  intros S H. split.
  - eexists. exact lowered_shape.
  - intros xs ys c X Y C.
    destruct (carry_agrees P S H xs ys c X Y C) as [zs [D [M [R L]]]].
    exists zs. split; [exact D|]. split; [exact M|]. split; [exact L|].
    split; apply total_call; [exact R|exact (smaller P S H _ _ _ _ L)].
Qed.
Print Assumptions checked_lowering.
