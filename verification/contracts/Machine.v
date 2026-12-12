(* Continuation lemmas for Búri's actual machine, including special forms
   outside the structural certificate language. No fuel or evaluation oracle. *)
From Coq Require Export List ZArith NArith String Bool Lia.
From Buri Require Export Observation KLSyntax KLValue KLSemantics KLMetatheory ContractLogic ContractCert.
Export ListNotations Observation.Observation KLSyntax.KLSyntax KLValue.KLValue
 KLSemantics.KLSemantics ContractLogic.ContractLogic ContractCert.ContractCert.

Definition int z := VNum (NInt z).
Section Execution.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Definition runs rho e v :=
  forall k Phi h, term P Phi h (Cfg (Ret v) k s) ->
                  term P Phi h (Cfg (Eval rho e) k s).
Definition invokes f vs v :=
  forall k Phi h, term P Phi h (Cfg (Ret v) k s) ->
                  term P Phi h (Cfg (Ret (VPartial f [])) (KApply vs :: k) s).

Ltac push_frame :=
  eapply term_tau; [cbn [next ctl kont mem eval_move ret_move]; unfold push; rewrite stack; reflexivity|].
Ltac tau := eapply term_tau; [reflexivity|].

Lemma literal rho e v : atom rho e = Some v -> runs rho e v.
Proof. intros A k Phi h T. eapply term_tau; [apply atom_next; exact A|exact T]. Qed.

Lemma binding rho x a b u v :
  runs rho a u -> runs ((x,u)::rho) b v -> runs rho (ELet x a b) v.
Proof. intros A B k Phi h T. push_frame. apply A. tau. now apply B. Qed.

Lemma branch rho c a b (test : bool) v :
  runs rho c (VBool test) -> runs rho (if test then a else b) v ->
  runs rho (EIf c a b) v.
Proof. intros C B k Phi h T. push_frame. apply C. destruct test; tau; now apply B. Qed.

Lemma short rho a b :
  runs rho a (VBool false) -> runs rho (EAnd a b) (VBool false).
Proof. intros A k Phi h T. push_frame. apply A. tau. exact T. Qed.

Lemma both rho a b test :
  runs rho a (VBool true) -> runs rho b (VBool test) -> runs rho (EAnd a b) (VBool test).
Proof. intros A B k Phi h T. push_frame. apply A. push_frame. apply B. tau. exact T. Qed.

Lemma select_case rho c b rest v :
  runs rho c (VBool true) -> runs rho b v -> runs rho (ECond ((c,b)::rest)) v.
Proof. intros C B k Phi h T. push_frame. apply C. tau. now apply B. Qed.
Lemma skip_case rho c b rest v :
  runs rho c (VBool false) -> runs rho (ECond rest) v -> runs rho (ECond ((c,b)::rest)) v.
Proof. intros C B k Phi h T. push_frame. apply C. tau. now apply B. Qed.

Ltac finish_call F T := eapply term_next; [|apply F; exact T]; reflexivity.
Lemma call1 rho f a u v :
  runs rho a u -> invokes f [u] v -> runs rho (ECall f [a]) v.
Proof. intros A F k Phi h T. push_frame. apply A. finish_call F T. Qed.

Lemma call2 rho f a b u w v :
  runs rho a u -> runs rho b w -> invokes f [u;w] v -> runs rho (ECall f [a;b]) v.
Proof. intros A B F k Phi h T. push_frame. apply A. tau. apply B. finish_call F T. Qed.

Lemma call3 rho f a b c u w z v :
  runs rho a u -> runs rho b w -> runs rho c z -> invokes f [u;w;z] v ->
  runs rho (ECall f [a;b;c]) v.
Proof. intros A B C F k Phi h T. push_frame. apply A. tau. apply B. tau. apply C. finish_call F T. Qed.

Lemma total_call f args v :
  invokes f args v ->
  app_sem P (fun _ => False) Total (VPartial f []) args (fun s' => s' = s)
    (fun r s' t => r = v /\ s' = s /\ t = []) (fun _ _ _ => False).
Proof.
  intros F n j L Phi h k s' Ok -> [Q E]. apply F.
  specialize (Q v s [] ltac:(auto)). now rewrite app_nil_r in Q.
Qed.
End Execution.

(* Keep global lookup explicit. In particular, these rules cannot be used
   after a redefinition without proving the corresponding lookup again. *)
Definition installed s p :=
  lookup (t (prim_name p)) (gfuns s) = Some (FPrim p).
Definition user s f ps b := lookup f (gfuns s) = Some (FUser ps b).

Section Globals.
Variable P : profile.
Variable s : store.
Lemma enter f ps b args v :
  user s f ps b -> List.length args = List.length ps ->
  runs P s (combine ps args) b v -> invokes P s f args v.
Proof.
  unfold user. intros H L B k Phi h T. eapply term_tau; [|apply B; exact T].
  cbn [next ctl mem kont ret_move apply_value app]. unfold call_named.
  rewrite H, <- L, Nat.ltb_irrefl, firstn_all, skipn_all. reflexivity.
Qed.
Ltac primitive :=
  unfold installed; intros H k Phi h T; eapply term_tau; [|exact T];
  cbn [next ctl mem kont ret_move apply_value app]; unfold call_named;
  cbn [prim_name] in H; rewrite H; reflexivity.
Lemma cons_ok a b : installed s PCons -> invokes P s (t "cons") [a;b] (VCons a b).
Proof. primitive. Qed.
Lemma hd_ok a b : installed s PHd -> invokes P s (t "hd") [VCons a b] a.
Proof. primitive. Qed.
Lemma tl_ok a b : installed s PTl -> invokes P s (t "tl") [VCons a b] b.
Proof. primitive. Qed.
Lemma pair_ok a b : installed s PConsP -> invokes P s (t "cons?") [VCons a b] (VBool true).
Proof. primitive. Qed.
Lemma nil_ok : installed s PEqual -> invokes P s (t "=") [VNil;VNil] (VBool true).
Proof. primitive. Qed.
Lemma not_nil_ok a b : installed s PEqual -> invokes P s (t "=") [VNil;VCons a b] (VBool false).
Proof. primitive. Qed.
Lemma eq_ok a b : installed s PEqual -> invokes P s (t "=") [int a;int b] (VBool (Z.eqb a b)).
Proof. primitive. Qed.
Lemma plus_ok a b : installed s PAdd -> invokes P s (t "+") [int a;int b] (int (a+b)).
Proof. primitive. Qed.
Lemma minus_ok a b : installed s PSub -> invokes P s (t "-") [int a;int b] (int (a-b)).
Proof. primitive. Qed.
Lemma gt_ok a b : installed s PGt -> invokes P s (t ">") [int a;int b] (VBool (Z.gtb a b)).
Proof. primitive. Qed.
End Globals.
