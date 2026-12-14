(* Both outcomes share a single execution prefix, including the saved link,
   the pointer read and all 129 bytes of the command. *)
Require Import Link CheckedAdd AddFlag armv9_types Segment WrapperSeed QuietMemory
  EntryMemory DecimalStrings DecimalLinkStrings DecimalStartup DecimalPrepared
  DecimalParsed DecimalEndPath.
Require DecimalApplication.
Open Scope Z_scope.

Definition decimal_execution_prefix write x y ram rs :=
  log_level (link_ram ram) = 0 /\ decimal_strings (link_ram ram) /\
  startup_path x y ram
    (progresses regstate (parse_checked (link_ram ram))
      (arithmetic_paths write x y (link_ram ram))) rs.

Theorem decimal_from_wrapper write x y ram rs :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  decimal_prepared x y ram rs -> decimal_execution_prefix write x y ram rs.
Proof.
  intros X Y W (Start&Request&Strings&Level&_).
  split;[now rewrite saved_level|].
  split;[now apply decimal_link_strings|].
  apply decimal_startup_lift;[exact Start|].
  intros q Ready. exact (parsed_arithmetic write x y ram q X Y W Request Ready).
Qed.

Theorem decimal_wrapper_witness write x y :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  DecimalApplication.valid (decimal_layout x y) x y /\
  decimal_prepared x y (prepared_ram x y) wrapper_registers /\
  decimal_execution_prefix write x y (prepared_ram x y) wrapper_registers.
Proof.
  intros X Y W. pose proof (prepared_pair x y X Y) as Ready.
  split;[exact (decimal_layout_valid x y)|]. split;[exact Ready|].
  exact (decimal_from_wrapper write x y _ _ X Y W Ready).
Qed.
Print Assumptions decimal_wrapper_witness.
