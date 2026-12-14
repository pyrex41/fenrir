(* LaunchBridge — an inhabited, source-bound launch contract.

   The application model has two deliberately separate contracts.  [valid]
   fixes the ABI addresses and input bytes, while [entry_facts] fixes the
   concrete Búri register and memory image at the wrapper entry.  This bridge
   packages witnesses for both contracts.  Keeping the witnesses explicit is
   useful to the composition theorem: no reachability claim is smuggled into
   a later execution lemma.
 *)
Require Import Application EntryFacts WrapperRam WrapperSeed WrapperChecked.

Open Scope Z_scope.

Theorem concrete_launch x y :
  I64 x -> I64 y ->
  exists l write,
    Application.valid l x y /\ Application.full_write write /\
    entry_facts x y (wrapper_ram x y) wrapper_registers.
Proof.
  intros X Y.
  destruct (launch_exists x y) as (l & L).
  destruct host_exists as (write & W).
  destruct wrapper_initialized as (Ready & Enc & Stack & PC & Info).
  exists l, write.
  split; [exact L|].
  split; [exact W|].
  unfold entry_facts.
  repeat split; try assumption.
  - exact (wrapper_info x y).
  - exact (wrapper_request x y X Y).
  - exact (wrapper_strings x y).
Qed.

Print Assumptions concrete_launch.
