(* The runtime call at 0x1000e4 has returned. Establish wrapper readiness
   from the live X20 and SP, without specifying the old X0. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import Link CheckedAdd SailNext SailSuccess SailRetry SailStep SailOpening SailReporter SailStage
  SiteWalk SiteReady WrapperSeed DecimalStartup DecimalPrepared
  DecimalOptionRun DecimalQuietCopy DecimalQuietSetter DecimalOptionRam DecimalBootMove.
Import Defs.
Open Scope Z.

Definition heap_return rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = Ox"0000000000140000" /\
  register_lookup _PC rs = Ox"00000000001000E8" /\
  register_lookup R20 rs = Ox"0000000000108000".

Lemma heap_return_inhabited : exists rs, heap_return rs.
Proof.
  exists (register_set R20 (Ox"0000000000108000")
    (register_set _PC (Ox"00000000001000E8") wrapper_registers)).
  destruct wrapper_initialized as (R&E&S&_).
  split;[preserve_ready;exact R|]. unfold sp in *. simplify_regs.
  exact (conj E (conj S (conj eq_refl eq_refl))).
Qed.

Theorem heap_to_wrapper x y a b reply handler rs :
  I64 x -> I64 y ->
  match_and_set a b reply (copy_quiet (option_ram x y)) = Some handler ->
  heap_return rs ->
  (exists last, decimal_boot_move_instr rs last) /\
  forall last, decimal_boot_move_instr rs last ->
    decimal_prepared x y (publish_input (contents handler)) last.
Proof.
  intros X Y H (R&E&S&P&Info).
  destruct (quiet_to_prepared x y a b reply X Y) as (_&_&After).
  destruct (After handler H) as (_&_&((_&_&_&_&_&Ptr)&Rest)).
  split.
  - exists (decimal_boot_move_next rs).
    exact (proj2 (decimal_boot_move_loaded _ _ P E) eq_refl).
  - intros last Step. apply (decimal_boot_move_loaded _ _ P E) in Step.
    subst last. split;[|exact Rest].
    unfold decimal_boot_move_next,pc_next,decimal_boot_move_state,reset,clear_branch.
    split;[preserve_ready;exact R|].
    unfold sp in S |- *. simplify_regs. rewrite P.
    exact (conj E (conj S (conj eq_refl (conj Info Ptr)))).
Qed.
Print Assumptions heap_return_inhabited.
Print Assumptions heap_to_wrapper.
