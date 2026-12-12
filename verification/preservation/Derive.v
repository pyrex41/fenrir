(* Exact, silent, store-preserving derivations in Búri's Total calculus.
   Named applications discharge aj_sem with primitive steps or a strictly
   smaller call. No hypothesis is admitted to the contract context. *)
Require Import Machine.

Section Rules.
Variable P : profile.
Variable s : store.
Definition fixed : pre := fun s' => s' = s.
Definition out {A:Type} (v:A) := fun (r:A) (s':store) (t:trace) => r = v /\ s' = s /\ t = [].
Definition never : epost := fun _ _ _ => False.
Definition proves rho e v :=
  deriv P (fun _ => False) Total [] fixed rho e (out v) never.

Lemma interpret rho e v :
  stack_limit P = None -> heap_limit P = None -> proves rho e v -> runs P s rho e v.
Proof.
  intros S H D k Phi h T.
  assert (policy_ok P (fun _ => False)) as OK by (split; congruence).
  pose proof (deriv_sound P (fun _ => False) OK Total [] _ _ _ _ _
      ltac:(intros n c I; inversion I) D) as A.
  apply (A 0 0 (Nat.le_refl _) Phi h k s); [intros h' r F; contradiction|reflexivity|].
  split; [intros w s' t [-> [-> ->]]; now rewrite app_nil_r|intros x s' t []].
Qed.

Lemma d_val rho e v : atom rho e = Some v -> proves rho e v.
Proof.
  intro A. unfold proves. eapply r_conseq with (Q':=out v) (E':=never).
  - eapply r_val;exact A.
  - intros s' ->. repeat split.
  - auto.
  - auto.
Qed.

Ltac open_post := intros ? ? ? [-> [-> ->]].
Lemma d_let rho x a b u v :
  proves rho a u -> proves ((x,u)::rho) b v -> proves rho (ELet x a b) v.
Proof. intros A B. eapply r_let; [exact A|open_post; exact B]. Qed.

Lemma d_if rho e a b (test:bool) v :
  proves rho e (VBool test) -> proves rho (if test then a else b) v ->
  proves rho (EIf e a b) v.
Proof.
  intros A B. eapply r_if; [exact A| | |].
  - intros s' t [V [-> ->]]. inversion V; subst; exact B.
  - intros s' t [V [-> ->]]. inversion V; subst; exact B.
  - open_post. intros N. exfalso. apply (N test). reflexivity.
Qed.

Lemma d_call rho f args vs v :
  dargs P (fun _ => False) Total [] fixed rho args (TCall f) (out vs) never ->
  invokes P s f vs v -> proves rho (ECall f args) v.
Proof. intros A F. eapply r_call; [exact A|open_post; apply aj_sem; now apply total_call]. Qed.

Ltac arg A := eapply da_cons; [exact A|open_post].
Ltac last_arg A :=
  apply da_one; eapply r_conseq; [exact A|auto|open_post; repeat split|auto].
Lemma d1 rho f a u v :
  proves rho a u -> invokes P s f [u] v -> proves rho (ECall f [a]) v.
Proof. intros A F. eapply d_call; [|exact F]. last_arg A. Qed.
Lemma d2 rho f a b u w v :
  proves rho a u -> proves rho b w -> invokes P s f [u;w] v ->
  proves rho (ECall f [a;b]) v.
Proof. intros A B F. eapply d_call; [|exact F]. arg A. last_arg B. Qed.
Lemma d3 rho f a b c u w z v :
  proves rho a u -> proves rho b w -> proves rho c z -> invokes P s f [u;w;z] v ->
  proves rho (ECall f [a;b;c]) v.
Proof. intros A B C F. eapply d_call; [|exact F]. arg A. arg B. last_arg C. Qed.
End Rules.
