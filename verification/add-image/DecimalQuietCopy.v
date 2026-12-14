(* The command parser reserves 144 bytes below the wrapper stack pointer.
   Its quiet literal occupies offset 96. The loads overlap by two bytes. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes ArgumentBytes
  CompareOption DecimalStrings DecimalMemory.
Require DecimalLoaded DecimalProcess.
Open Scope Z_scope.

Definition quiet_address : Z := 0x1053d0.
Definition quiet_copy_address : Z := 0x140000 - 144 + 96.
Definition copy_quiet (m:memory) :=
  let first := store 8 m quiet_copy_address (load 8 m quiet_address) in
  store 8 first (quiet_copy_address+6) (load 8 first (quiet_address+6)).

Lemma quiet_copy_words :
  DecimalLoaded.read_at 5 0x101da0 4 = Some 0x90000023 /\
  DecimalLoaded.read_at 5 0x101da4 4 = Some 0x910f4063 /\
  DecimalLoaded.read_at 5 0x101da8 4 = Some 0xa9b77bfd /\
  DecimalLoaded.read_at 5 0x101dc4 4 = Some 0xf9400066 /\
  DecimalLoaded.read_at 5 0x101dd4 4 = Some 0xf90033e6 /\
  DecimalLoaded.read_at 5 0x101de0 4 = Some 0x910183f4 /\
  DecimalLoaded.read_at 5 0x101e30 4 = Some 0xf8406063 /\
  DecimalLoaded.read_at 5 0x101e34 4 = Some 0xf8006283 /\
  load 8 decimal_image_ram quiet_address = 0x3a356f6c6f732d2d /\
  load 8 decimal_image_ram (quiet_address+6) = 0x74656975713a35.
Proof. vm_compute. repeat split. Qed.

Lemma quiet_copy_frame m q :
  q < quiet_copy_address \/ quiet_copy_address+14 <= q ->
  copy_quiet m q = m q.
Proof.
  intro Q. unfold copy_quiet. repeat rewrite unchanged by
    (change (Z.of_nat 8) with 8;lia). reflexivity.
Qed.

Lemma quiet_copy_exact m :
  load 8 m quiet_address = 0x3a356f6c6f732d2d ->
  load 8 m (quiet_address+6) = 0x74656975713a35 ->
  bytes (copy_quiet m) quiet_copy_address 13 = DecimalProcess.quiet /\
  copy_quiet m (quiet_copy_address+13) = 0.
Proof.
  intros A B. unfold copy_quiet. rewrite load_frame by
    (left;unfold quiet_address,quiet_copy_address;change (Z.of_nat 8) with 8;lia).
  rewrite A,B. vm_compute. now split.
Qed.

Definition option_ram x y := prepend_option (decimal_command_region x y).

Lemma option_arguments x y : I64 x -> I64 y ->
  arg_bytes x y (option_ram x y).
Proof.
  intros X Y. pose proof (decimal_wrapper_request x y X Y) as R.
  change (bytes (decimal_wrapper_ram x y) 0x131000 129 = Request.request x y) in R.
  unfold arg_bytes,option_ram. rewrite prefix_suffix,suffix_unchanged by lia.
  unfold Process.arguments. rewrite <- R. reflexivity.
Qed.
Print Assumptions option_arguments.
