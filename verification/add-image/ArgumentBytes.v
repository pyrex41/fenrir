(* A possible contiguous argument region, without a boot reachability claim. *)
Require Import Link CheckedAdd AddFlag Application Process Request FrameBytes DiagnosticBytes
  EntryBuffer WrapperRam DigitRead.
From Coq Require Import Lia.
Open Scope Z_scope.

Definition arg_base : Z := 0x130ff2.
Definition arg_bytes x y ram :=
  DiagnosticBytes.bytes ram arg_base 143 = Process.arguments x y.
Definition prepend_option (m:memory) : memory := fun p =>
  if ((arg_base <=? p) && (p <? 0x131000))%bool
  then List.nth (Z.to_nat (p-arg_base)) (Process.quiet ++ [32])%list 0
  else m p.

Lemma option_frame m p : p < arg_base \/ 0x131000 <= p ->
  prepend_option m p = m p.
Proof.
  intro A. unfold prepend_option.
  destruct (Z.leb_spec arg_base p); destruct (Z.ltb_spec p 0x131000);try lia;reflexivity.
Qed.

Lemma suffix_unchanged m p n : 0x131000 <= p ->
  DiagnosticBytes.bytes (prepend_option m) p n = DiagnosticBytes.bytes m p n.
Proof.
  revert p. induction n;intros p P;[reflexivity|].
  cbn [DiagnosticBytes.bytes]. rewrite option_frame by lia. rewrite IHn by lia. reflexivity.
Qed.

Lemma prefix_suffix m :
  DiagnosticBytes.bytes (prepend_option m) arg_base 143 =
  (Process.quiet ++ [32] ++ DiagnosticBytes.bytes (prepend_option m) 0x131000 129)%list.
Proof. reflexivity. Qed.

Theorem argument_witness x y : I64 x -> I64 y ->
  arg_bytes x y (prepend_option (wrapper_ram x y)) /\
  request_buffer x y (prepend_option (wrapper_ram x y)).
Proof.
  intros X Y. pose proof (wrapper_request x y X Y) as R.
  change (DiagnosticBytes.bytes (wrapper_ram x y) 0x131000 129 = Request.request x y) in R.
  split.
  - unfold arg_bytes. rewrite prefix_suffix,suffix_unchanged by lia. now rewrite R.
  - change (DiagnosticBytes.bytes (prepend_option (wrapper_ram x y)) 0x131000 129 = Request.request x y).
    rewrite suffix_unchanged by lia. exact R.
Qed.

Lemma separator_byte x y ram : arg_bytes x y ram -> ram (arg_base+13) = 32.
Proof.
  intro B. pose proof (nth_memory 143 ram arg_base 13 ltac:(lia)) as N.
  unfold arg_bytes in B. rewrite B in N. symmetry. exact N.
Qed.
Print Assumptions option_frame.
Print Assumptions suffix_unchanged.
Print Assumptions prefix_suffix.
Print Assumptions argument_witness.
Print Assumptions separator_byte.
