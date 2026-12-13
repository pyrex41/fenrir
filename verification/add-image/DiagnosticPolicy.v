(* A successful result binds both the reported length and the cell.
   Keep the negative checks independent of the concrete ELF contents. *)
Require Import Link Image Loaded Application FrameBytes DiagnosticBytes.
Open Scope Z_scope.

Lemma finish_cell write l cell chunks status out :
  finish write l status cell chunks = Some out ->
  delivered write chunks = true /\ snd out = cell.
Proof.
  unfold finish. destruct (delivered write chunks);[|discriminate].
  intros H. inversion H. now split.
Qed.

Lemma diagnostic_success write l m pc flag out :
  ram_report write l m pc flag = Some out ->
  let ptr := load 8 m slot in
  pc = caller /\ flag <> 0 /\ snd out = ptr /\
  exists n, count_to_zero m ptr 128 = Some n /\
    write 1 (bytes m (adr 35) 15) = 15 /\
    write 1 (bytes m ptr n) = Z.of_nat n.
Proof.
  unfold ram_report.
  destruct ((pc =? caller) && negb (flag =? 0))%bool eqn:E;[|discriminate].
  apply Bool.andb_true_iff in E. destruct E as (PC&Flag).
  apply Z.eqb_eq in PC. apply Bool.negb_true_iff,Z.eqb_neq in Flag.
  destruct (count_to_zero m (load 8 m slot) 128) as [n|] eqn:Count;[|discriminate].
  intro Result. destruct (finish_cell _ _ _ _ _ _ Result) as (W&Ptr).
  split;[exact PC|]. split;[exact Flag|]. split;[exact Ptr|]. exists n.
  split;[reflexivity|].
  assert (Len:forall k p, List.length (bytes m p k) = k).
  { induction k; intro p; [reflexivity|]. cbn [bytes List.length]. now rewrite IHk. }
  cbn [delivered] in W. rewrite !Len in W.
  apply Bool.andb_true_iff in W. destruct W as (A&B).
  apply Bool.andb_true_iff in B. split;[apply Z.eqb_eq in A;exact A|destruct B as (B& _);apply Z.eqb_eq in B;exact B].
Qed.

Theorem wrong_location write l m pc flag :
  load 8 m slot <> message ->
  ram_report write l m pc flag <> Some (resume l,stack l,1,[prefix;site],message).
Proof.
  intros Bad H. destruct (diagnostic_success _ _ _ _ _ _ H) as (_&_&Cell&_).
  apply Bad. symmetry. exact Cell.
Qed.

Theorem short_diagnostic write l m pc flag out :
  strings m -> load 8 m slot = message ->
  (write 1 prefix <> 15 \/ write 1 site <> Z.of_nat (List.length site)) ->
  ram_report write l m pc flag <> Some out.
Proof.
  intros S Ptr Bad H.
  destruct (diagnostic_success _ _ _ _ _ _ H) as (_&_&_&n&Count&A&B).
  destruct (diagnostic_buffers m S) as (F&G&J).
  rewrite Ptr,G in Count. assert (N:n = List.length site) by congruence. subst n.
  replace (adr 35) with (app+196) in A by reflexivity.
  rewrite F in A. rewrite Ptr,J in B. tauto.
Qed.
Print Assumptions diagnostic_success.
Print Assumptions wrong_location.
Print Assumptions short_diagnostic.
Lemma no_terminator fuel m p :
  (forall q, p <= q < p + Z.of_nat fuel -> m q <> 0) ->
  count_to_zero m p fuel = None.
Proof.
  revert p. induction fuel;intros p N;[reflexivity|].
  rewrite Nat2Z.inj_succ in N. cbn [count_to_zero].
  rewrite (proj2 (Z.eqb_neq _ _) (N p ltac:(lia))),IHfuel;[reflexivity|].
  intros q Q. apply N. lia.
Qed.
Theorem missing_terminator write l m pc flag out :
  let p := load 8 m slot in
  (forall q, p <= q < p + 128 -> m q <> 0) ->
  ram_report write l m pc flag <> Some out.
Proof.
  intros p N H. destruct (diagnostic_success _ _ _ _ _ _ H) as (_&_&_&n&Count&_).
  rewrite (no_terminator 128 m (load 8 m slot) N) in Count. discriminate.
Qed.
Print Assumptions missing_terminator.
