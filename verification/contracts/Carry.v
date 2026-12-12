(* Total correctness of the installed add-carry, on all proper digit lists.
   This proof works directly on ECond and EAnd, without a lowering lemma. *)
Require Import Machine CarryTerm.
Open Scope Z_scope.

Definition digits := Forall (fun d : Z => 0 <= d <= 9).
Fixpoint magnitude (xs : list Z) : Z :=
  match xs with [] => 0 | d :: ds => d + 10 * magnitude ds end.
Fixpoint encoded (xs : list Z) : value :=
  match xs with [] => VNil | d :: ds => VCons (int d) (encoded ds) end.
Definition rank (xs ys : list Z) : nat :=
  (2 * Nat.max (List.length xs) (List.length ys) +
    match xs, ys with [], _::_ | _::_, [] => 1 | _, _ => 0 end)%nat.

Lemma left_pad y ys : (rank [0%Z] (y::ys) < rank [] (y::ys))%nat.
Proof. unfold rank. cbn [List.length Nat.max]. lia. Qed.
Lemma right_pad x xs : (rank (x::xs) [0%Z] < rank (x::xs) [])%nat.
Proof. unfold rank. rewrite (Nat.max_comm _ (List.length [0%Z])), (Nat.max_comm _ (List.length [])).
 cbn [List.length Nat.max]. lia. Qed.
Lemma advance x y xs ys : (rank xs ys < rank (x::xs) (y::ys))%nat.
Proof. unfold rank. cbn [List.length Nat.max]. destruct xs, ys; lia. Qed.

Section Carry.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis def : user s carry_name carry_params carry_body.
Hypothesis prim : forall p, installed s p.
Definition call_carry xs ys c zs :=
  invokes P s carry_name [encoded xs; encoded ys; int c] (encoded zs).

Ltac data :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|data|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|data|data|
        first [apply nil_ok|apply not_nil_ok|apply eq_ok|apply cons_ok|
               apply plus_ok|apply minus_ok|apply gt_ok]; apply prim]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|data]] | eapply both; [exact stack|data|data]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both; [exact stack|data|data]
  | |- runs _ _ _ _ _ => apply literal; reflexivity
  end.
Ltac begin_call :=
  unfold call_carry; eapply enter; [exact def|reflexivity|]; unfold carry_body.
Ltac take := eapply select_case; [exact stack|data|].
Ltac skip := eapply skip_case; [exact stack|data|].
Ltac recur H := eapply call3; [exact stack|data|data|data|exact H].

Lemma carry_base c : 0 <= c <= 1 ->
  exists zs, digits zs /\ magnitude zs = c /\ call_carry [] [] c zs.
Proof.
  intros C. assert (c = 0 \/ c = 1) as [-> | ->] by lia.
  - exists []. split; [constructor|]. split; [reflexivity|].
    begin_call. take. data.
  - exists [1]. split; [repeat constructor; lia|]. split; [reflexivity|].
    begin_call. skip. take. data.
Qed.

Lemma carry_left y ys c zs :
  call_carry [0] (y::ys) c zs -> call_carry [] (y::ys) c zs.
Proof. intros H. begin_call. skip. skip. take. recur H. Qed.

Lemma carry_right x xs c zs :
  call_carry (x::xs) [0] c zs -> call_carry (x::xs) [] c zs.
Proof. intros H. begin_call. skip. skip. skip. take. recur H. Qed.

Ltac add_heads :=
  begin_call; skip; skip; skip; skip; take; eapply binding; [exact stack|data|].
Ltac compare_heads E :=
  eapply branch; [exact stack|data|]; rewrite E; cbn iota.
Ltac output H := eapply call2; [exact stack|data|recur H|apply cons_ok; apply prim].

Lemma carry_high x xs y ys c zs : 9 < x+(y+c) ->
  call_carry xs ys 1 zs ->
  call_carry (x::xs) (y::ys) c ((x+(y+c)-10)::zs).
Proof.
  intros G H. apply Z.gtb_lt in G. add_heads. compare_heads G. output H.
Qed.
Lemma carry_low x xs y ys c zs : x+(y+c) <= 9 ->
  call_carry xs ys 0 zs ->
  call_carry (x::xs) (y::ys) c ((x+(y+c))::zs).
Proof.
  intros L H. assert (Z.gtb (x+(y+c)) 9 = false) as G by
    (apply Bool.not_true_is_false; rewrite Z.gtb_lt; lia).
  add_heads. compare_heads G. output H.
Qed.

Theorem carry_correct xs ys c :
  digits xs -> digits ys -> 0 <= c <= 1 ->
  exists zs, digits zs /\ magnitude zs = magnitude xs + magnitude ys + c /\
             call_carry xs ys c zs.
Proof.
  remember (rank xs ys) as n eqn:E.
  revert xs ys c E. induction n using lt_wf_ind.
  intros [|x xs] [|y ys] c E X Y C; subst n.
  - now apply carry_base.
  - destruct (H _ (left_pad y ys) _ _ c eq_refl ltac:(repeat constructor; lia) Y C)
      as [zs [Zs [M R]]].
    exists zs. split; [exact Zs|]. split; [exact M|now apply carry_left].
  - destruct (H _ (right_pad x xs) _ _ c eq_refl X ltac:(repeat constructor; lia) C)
      as [zs [Zs [M R]]].
    exists zs. split; [exact Zs|]. split; [exact M|now apply carry_right].
  - inversion X; inversion Y; subst.
    specialize (H _ (advance x y xs ys) xs ys).
    destruct (Z_lt_ge_dec 9 (x+(y+c))) as [G|G].
    + destruct (H 1 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia))
        as [zs [Zs [M R]]].
      exists ((x+(y+c)-10)::zs). split; [constructor; [lia|exact Zs]|].
      split; [cbn [magnitude]; lia|now apply carry_high].
    + destruct (H 0 eq_refl ltac:(assumption) ltac:(assumption) ltac:(lia))
        as [zs [Zs [M R]]].
      exists ((x+(y+c))::zs). split; [constructor; [lia|exact Zs]|].
      split; [cbn [magnitude]; lia|apply carry_low; [lia|exact R]].
Qed.
End Carry.

Definition carry_store :=
  Store [] [] ((carry_name, FUser carry_params carry_body) ::
    map (fun p => (t (prim_name p), FPrim p)) all_prims).

(* Explicit Búri Total application contract in a concrete initial store.
   No exceptions, no output events, no global mutation, no host hypotheses. *)
Theorem carry_total P xs ys c :
  stack_limit P = None -> digits xs -> digits ys -> 0 <= c <= 1 ->
  exists zs, digits zs /\ magnitude zs = magnitude xs + magnitude ys + c /\
    app_sem P (fun _ => False) Total (VPartial carry_name [])
      [encoded xs; encoded ys; int c] (fun s => s = carry_store)
      (fun v s t => v = encoded zs /\ s = carry_store /\ t = [])
      (fun _ _ _ => False).
Proof.
  intros Stack X Y C.
  assert (forall p, installed carry_store p) as I by (intros []; reflexivity).
  destruct (carry_correct P carry_store Stack eq_refl I xs ys c X Y C) as [zs [D [M R]]].
  exists zs. split; [exact D|]. split; [exact M|now apply total_call].
Qed.
Print Assumptions carry_total.

(* This quantifies over all oracle functions. The chosen postcondition
   forces a silent normal result and witnesses sufficient evaluator fuel. *)
Theorem carry_run P W respond tick (world : W) xs ys c :
  stack_limit P = None -> digits xs -> digits ys -> 0 <= c <= 1 ->
  exists zs n, digits zs /\ magnitude zs = magnitude xs + magnitude ys + c /\
    krun P W respond tick n
      (Cfg (Ret (VPartial carry_name []))
        [KApply [encoded xs; encoded ys; int c]] carry_store) world =
    VDone [] (Normal (encoded zs)).
Proof.
  intros Stack X Y C.
  assert (forall p, installed carry_store p) as I by (intros []; reflexivity).
  destruct (carry_correct P carry_store Stack eq_refl I xs ys c X Y C) as [zs [D [M R]]].
  pose (end_state := fun (t : trace) (o : kl_outcome) => t = [] /\ o = Normal (encoded zs)).
  specialize (R [] end_state [] ltac:(eapply term_final; [reflexivity|split; reflexivity])).
  destruct (term_run P W respond tick end_state [] _ world R) as [n [t [o [A [B F]]]]].
  cbn in B. subst t o. exists zs, n. auto.
Qed.
Print Assumptions carry_run.
