(* The same memory contains the input and stack copy. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes ArgumentBytes
  CompareOption DecimalStrings DecimalMemory DecimalQuietCopy.
Require DecimalProcess.
Open Scope Z_scope.

Lemma option_load x y n p : p + Z.of_nat n <= arg_base ->
  load n (option_ram x y) p = load n decimal_image_ram p.
Proof.
  revert p. induction n;intros p H;[reflexivity|].
  rewrite Nat2Z.inj_succ in H. cbn [load]. rewrite IHn by lia.
  f_equal. unfold option_ram. rewrite option_frame by lia.
  unfold decimal_command_region. unfold arg_base in H.
  rewrite (proj2 (Z.leb_gt 0x131000 p) ltac:(lia)). reflexivity.
Qed.

Lemma copied_arguments x y : I64 x -> I64 y ->
  arg_bytes x y (copy_quiet (option_ram x y)).
Proof.
  intros X Y. pose proof (option_arguments x y X Y) as R.
  unfold arg_bytes in *. rewrite <- R.
  assert (K:forall n p, p + Z.of_nat n <= quiet_copy_address ->
    bytes (copy_quiet (option_ram x y)) p n = bytes (option_ram x y) p n).
  { induction n;intros p H;[reflexivity|].
    rewrite Nat2Z.inj_succ in H. cbn [bytes]. rewrite quiet_copy_frame by lia.
    rewrite IHn by lia. reflexivity. }
  apply K. unfold arg_base,quiet_copy_address. change (Z.of_nat 143) with 143. lia.
Qed.

Theorem decimal_option_match x y : I64 x -> I64 y ->
  let m := copy_quiet (option_ram x y) in
  bytes m arg_base 143 = DecimalProcess.arguments x y /\
  bytes m quiet_copy_address 13 = DecimalProcess.quiet /\
  m (quiet_copy_address+13) = 0 /\
  bounded_compare 13 m arg_base m quiet_copy_address = 0 /\
  m (arg_base+13) = 32.
Proof.
  intros X Y m. pose proof (copied_arguments x y X Y) as Args.
  destruct quiet_copy_words as (_&_&_&_&_&_&_&_&A&B).
  destruct (quiet_copy_exact (option_ram x y)) as (Literal&End).
  - rewrite option_load;[exact A|]. unfold quiet_address,arg_base. change (Z.of_nat 8) with 8. lia.
  - rewrite option_load;[exact B|]. unfold quiet_address,arg_base. change (Z.of_nat 8) with 8. lia.
  - split;[exact Args|]. split;[exact Literal|]. split;[exact End|].
    exact (quiet_compare_and_separator x y m m quiet_copy_address Args Literal).
Qed.
Print Assumptions decimal_option_match.
