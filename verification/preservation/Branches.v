(* The fixed T-Match guard in typing/checker.shen. Branches can refer to
   distinct use sites. Their lengths, rather than the IDs, must coincide. *)
Require Import SideTerms Magnitudes.
Definition use_tree (rows : list (list value)) := values (map values rows).
Definition count (row : list value) := Z.of_nat (List.length row).
Fixpoint agree (rows : list (list value)) : bool :=
  match rows with
  | [] => true
  | x::rest => match rest with
    | [] => true
    | y::_ => Z.eqb (count x) (count y) && agree rest
    end
  end.

Section Branches.
Variable P : profile.
Hypothesis stack : stack_limit P = None.

Ltac atom_step := apply literal;reflexivity.
Ltac inspect_list :=
  lazymatch goal with
  | |- runs _ _ _ (ECall _ [_]) _ =>
      eapply call1; [exact stack|inspect_list|
        first [apply pair_ok;apply builtins |apply empty_pair;apply builtins |
               apply hd_ok;apply builtins |apply tl_ok;apply builtins |
               apply size_list; [exact stack|apply builtins|exact def_size_aux|exact def_size]]]
  | |- runs _ _ _ (ECall _ [_;_]) _ =>
      eapply call2; [exact stack|inspect_list|inspect_list|
        first [apply nil_ok|apply eq_ok]; apply builtins]
  | |- runs _ _ _ (EAnd _ _) (VBool false) =>
      first [solve [eapply short; [exact stack|inspect_list]]|
             eapply both;[exact stack|inspect_list|inspect_list]]
  | |- runs _ _ _ (EAnd _ _) (VBool true) => eapply both;[exact stack|inspect_list|inspect_list]
  | _ => atom_step
  end.
Ltac begin_test := eapply enter; [exact def_counts|reflexivity|]; unfold counts_body.
Ltac hit := eapply select_case; [exact stack|inspect_list|].
Ltac miss := eapply skip_case; [exact stack|inspect_list|].

Lemma compare_counts rho a b x y :
  runs P side_store rho a (int (count x)) -> runs P side_store rho b (int (count y)) ->
  runs P side_store rho (ECall (t "=") [a;b]) (VBool (Z.eqb (count x) (count y))).
Proof. intros A B. eapply call2; [exact stack|exact A|exact B|apply eq_ok,builtins]. Qed.

Theorem counts_total rows :
  invokes P side_store counts_name [use_tree rows] (VBool (agree rows)).
Proof.
  induction rows as [|x rest IH].
  - begin_test. miss. miss. hit. atom_step.
  - destruct rest as [|y ys].
    + begin_test. miss. hit. atom_step.
    + begin_test. hit. cbn [agree].
      destruct (Z.eqb (count x) (count y)) eqn:E.
      * eapply both; [exact stack| |eapply call1; [exact stack|inspect_list|exact IH]].
        replace (VBool true) with (VBool (Z.eqb (count x) (count y))) by now rewrite E. apply compare_counts;inspect_list.
      * eapply short; [exact stack|]. replace (VBool false) with (VBool (Z.eqb (count x) (count y))) by now rewrite E. apply compare_counts;inspect_list.
Qed.
End Branches.

Lemma all_equal x rows : agree (x::rows) = true <->
  Forall (fun y => List.length y = List.length x) rows.
Proof.
  revert x. induction rows as [|y ys IH]; intro x.
  - split; [constructor|reflexivity].
  - change ((Z.eqb (count x) (count y) && agree (y::ys))%bool = true <-> Forall (fun b => List.length b = List.length x) (y::ys)).
    rewrite Bool.andb_true_iff, Z.eqb_eq, IH, Forall_cons_iff.
    unfold count. split; intros [E L].
    + assert (List.length x = List.length y) by lia. now rewrite H.
    + rewrite <- E in L. split; [now rewrite E|exact L].
Qed.

Theorem one_use_per_arm prefix x rows :
  agree (x::rows) = true -> List.length (prefix ++ x) = 1%nat ->
  forall branch, In branch (x::rows) -> List.length (prefix ++ branch) = 1%nat.
Proof.
  intros E Total b [<-|I]; [exact Total|].
  apply all_equal in E. rewrite Forall_forall in E. rewrite !app_length in *.
  now rewrite (E b I).
Qed.
Print Assumptions counts_total.
Print Assumptions one_use_per_arm.
