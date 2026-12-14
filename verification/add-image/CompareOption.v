(* Executable bounded string comparison for the command-line parser. *)
From Coq Require Import Bool Lia List ZArith.
Require Import FrameBytes DiagnosticBytes Process ArgumentBytes.
Import ListNotations.
Open Scope Z_scope.

Fixpoint bounded_compare (bound : nat) (left : memory) (p : Z)
    (right : memory) (q : Z) : Z :=
  match bound with
  | O => 0
  | S rest =>
      let a := left p in
      let b := right q in
      if (a =? b) && negb (a =? 0)
      then bounded_compare rest left (p + 1) right (q + 1)
      else a - b
  end.

Fixpoint before_nul (bs : list Z) : list Z :=
  match bs with
  | [] => []
  | b :: rest => if b =? 0 then [] else b :: before_nul rest
  end.

Theorem bounded_compare_zero_iff n left p right q :
  bounded_compare n left p right q = 0 <->
  before_nul (DiagnosticBytes.bytes left p n) =
  before_nul (DiagnosticBytes.bytes right q n).
Proof.
  revert p q. induction n as [|n IH]; intros p q.
  - split; reflexivity.
  - cbn [bounded_compare DiagnosticBytes.bytes before_nul].
    destruct (Z.eqb_spec (left p) (right q)) as [Same|Different].
    + rewrite Same.
      destruct (Z.eqb_spec (right q) 0); cbn.
      * rewrite Z.sub_diag. split; reflexivity.
      * rewrite IH. split; congruence.
    + cbn. split; [lia|].
      destruct (Z.eqb_spec (left p) 0), (Z.eqb_spec (right q) 0);
        try discriminate; congruence.
Qed.

Lemma before_nul_exact bs : Forall (fun b => b <> 0) bs -> before_nul bs = bs.
Proof.
  induction 1 as [|b bs Nonzero Rest IH]; [reflexivity|].
  cbn [before_nul].
  rewrite (proj2 (Z.eqb_neq b 0) Nonzero), IH. reflexivity.
Qed.

Lemma before_nul_maximal cs : Forall (fun b => b <> 0) cs ->
  forall bs, length bs = length cs -> before_nul bs = cs -> bs = cs.
Proof.
  induction 1 as [|c cs Nonzero Rest IH]; intros [|b bs] Size Prefix;
    try discriminate; [reflexivity|].
  cbn [before_nul] in Prefix.
  destruct (b =? 0); [discriminate|].
  injection Prefix as Head Tail. subst b.
  f_equal. apply IH; [now injection Size|exact Tail].
Qed.

Lemma bytes_length n m p : length (DiagnosticBytes.bytes m p n) = n.
Proof.
  revert p. induction n; intro p; [reflexivity|].
  cbn [DiagnosticBytes.bytes length]. now rewrite IHn.
Qed.

Theorem bounded_compare_bytes_iff n left p right q :
  Forall (fun b => b <> 0) (DiagnosticBytes.bytes right q n) ->
  bounded_compare n left p right q = 0 <->
  DiagnosticBytes.bytes left p n = DiagnosticBytes.bytes right q n.
Proof.
  intro Nonzero. rewrite bounded_compare_zero_iff, (before_nul_exact _ Nonzero).
  split.
  - apply before_nul_maximal; [exact Nonzero|now rewrite !bytes_length].
  - intros Same. rewrite Same. now apply before_nul_exact.
Qed.

Lemma bytes_firstn m p n extra :
  firstn n (DiagnosticBytes.bytes m p (n + extra)) = DiagnosticBytes.bytes m p n.
Proof.
  revert p. induction n; intro p; [reflexivity|].
  cbn [Nat.add firstn DiagnosticBytes.bytes]. now rewrite IHn.
Qed.

Lemma quiet_length : length Process.quiet = 13%nat.
Proof. reflexivity. Qed.

Lemma quiet_nonzero : Forall (fun b => b <> 0) Process.quiet.
Proof. vm_compute. repeat constructor; discriminate. Qed.

Lemma quiet_argument_prefix x y ram : ArgumentBytes.arg_bytes x y ram ->
  DiagnosticBytes.bytes ram ArgumentBytes.arg_base 13 = Process.quiet.
Proof.
  intro Args. unfold ArgumentBytes.arg_bytes in Args.
  pose proof (f_equal (firstn 13) Args) as Prefix.
  change (firstn 13 (DiagnosticBytes.bytes ram ArgumentBytes.arg_base (13 + 130)) =
    Process.quiet) in Prefix.
  now rewrite (bytes_firstn ram ArgumentBytes.arg_base 13 130) in Prefix.
Qed.

(* The right window can be the literal or the parser's stack copy. *)
Theorem quiet_compare_prefix_iff ram p names name :
  DiagnosticBytes.bytes names name 13 = Process.quiet ->
  bounded_compare 13 ram p names name = 0 <->
  DiagnosticBytes.bytes ram p 13 = Process.quiet.
Proof.
  intro Name.
  assert (Nonzero : Forall (fun b => b <> 0) (DiagnosticBytes.bytes names name 13)).
  { rewrite Name. apply quiet_nonzero. }
  now rewrite (bounded_compare_bytes_iff 13 ram p names name Nonzero), Name.
Qed.

Theorem quiet_compare_zero x y ram names name :
  ArgumentBytes.arg_bytes x y ram ->
  DiagnosticBytes.bytes names name 13 = Process.quiet ->
  bounded_compare 13 ram ArgumentBytes.arg_base names name = 0.
Proof.
  intros Args Name. apply (quiet_compare_prefix_iff ram ArgumentBytes.arg_base names name Name).
  now apply (quiet_argument_prefix x y).
Qed.

Theorem quiet_compare_and_separator x y ram names name :
  ArgumentBytes.arg_bytes x y ram ->
  DiagnosticBytes.bytes names name 13 = Process.quiet ->
  bounded_compare 13 ram ArgumentBytes.arg_base names name = 0 /\
  ram (ArgumentBytes.arg_base + 13) = 32.
Proof.
  intros Args Name. split.
  - exact (quiet_compare_zero x y ram names name Args Name).
  - exact (ArgumentBytes.separator_byte x y ram Args).
Qed.

Print Assumptions bounded_compare_zero_iff.
Print Assumptions before_nul_exact.
Print Assumptions before_nul_maximal.
Print Assumptions bytes_length.
Print Assumptions bounded_compare_bytes_iff.
Print Assumptions bytes_firstn.
Print Assumptions quiet_length.
Print Assumptions quiet_nonzero.
Print Assumptions quiet_argument_prefix.
Print Assumptions quiet_compare_prefix_iff.
Print Assumptions quiet_compare_zero.
Print Assumptions quiet_compare_and_separator.
