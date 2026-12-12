(* Kernel 43.7 reverse and length on proper lists, including the actual
   tail-recursive helpers. The reverse error branch is never evaluated. *)
Require Import Machine Carry CompareTerms.
Open Scope Z_scope.

Fixpoint values (xs : list value) :=
  match xs with [] => VNil | v :: vs => VCons v (values vs) end.
Lemma encoded_values xs : encoded xs = values (map int xs).
Proof. induction xs; cbn; congruence. Qed.

Section Kernel.
Variable P : profile.
Variable s : store.
Hypothesis stack : stack_limit P = None.
Hypothesis prim : forall p, installed s p.
Hypothesis rev_aux_def : user s rev_aux_name rev_aux_params rev_aux_body.
Hypothesis reverse_def : user s reverse_name reverse_params reverse_body.
Hypothesis size_aux_def : user s size_aux_name size_aux_params size_aux_body.
Hypothesis size_def : user s size_name size_params size_body.

Ltac basic :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|basic|first [apply pair_ok|apply hd_ok|apply tl_ok]; apply prim]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|basic|basic|
        first [apply nil_ok|apply not_nil_ok|apply cons_ok|apply plus_ok]; apply prim]
  | _ => apply literal; reflexivity
  end.

Lemma reverse_acc xs acc :
  invokes P s rev_aux_name [values xs;values acc] (values (rev xs ++ acc)).
Proof.
  revert acc. induction xs as [|x xs IH]; intro acc.
  - eapply enter; [exact rev_aux_def|reflexivity|]. unfold rev_aux_body.
    eapply select_case; [exact stack|basic|basic].
  - cbn [rev]. rewrite <- app_assoc.
    eapply enter; [exact rev_aux_def|reflexivity|]. unfold rev_aux_body.
    eapply skip_case; [exact stack|basic|]. eapply select_case; [exact stack|basic|].
    eapply call2; [exact stack|basic|basic|exact (IH (x::acc))].
Qed.

Lemma reverse_list xs : invokes P s reverse_name [values xs] (values (rev xs)).
Proof.
  eapply enter; [exact reverse_def|reflexivity|]. unfold reverse_body.
  eapply call2; [exact stack|basic|basic|].
  pose proof (reverse_acc xs []) as R. now rewrite app_nil_r in R.
Qed.

Lemma reverse_digits xs : invokes P s reverse_name [encoded xs] (encoded (rev xs)).
Proof. rewrite !encoded_values, map_rev. apply reverse_list. Qed.

Lemma size_acc xs z :
  invokes P s size_aux_name [values xs;int z] (int (z + Z.of_nat (List.length xs))).
Proof.
  revert z. induction xs as [|x xs IH]; intro z.
  - replace (z + Z.of_nat (List.length (@nil value))) with z by (cbn;lia).
    eapply enter; [exact size_aux_def|reflexivity|]. unfold size_aux_body.
    eapply select_case; [exact stack|basic|basic].
  - replace (z + Z.of_nat (List.length (x::xs))) with
      (z + 1 + Z.of_nat (List.length xs)) by (cbn [List.length]; lia).
    eapply enter; [exact size_aux_def|reflexivity|]. unfold size_aux_body.
    eapply skip_case; [exact stack|basic|]. eapply select_case; [exact stack|basic|].
    eapply call2; [exact stack|basic|basic|exact (IH (z+1))].
Qed.

Lemma size_list xs : invokes P s size_name [values xs] (int (Z.of_nat (List.length xs))).
Proof.
  eapply enter; [exact size_def|reflexivity|]. unfold size_body.
  eapply call2; [exact stack|basic|basic|exact (size_acc xs 0)].
Qed.

Lemma size_digits xs : invokes P s size_name [encoded xs] (int (Z.of_nat (List.length xs))).
Proof.
  rewrite encoded_values. pose proof (size_list (map int xs)) as H.
  now rewrite map_length in H.
Qed.
End Kernel.
Print Assumptions reverse_list.
Print Assumptions size_list.
