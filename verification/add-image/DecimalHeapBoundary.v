(* At the end of the two loads, the restored registers must agree with
   the saved bytes. Establishing these facts from the loads is separate. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import Link FrameBytes SailNext SailReporter SiteWalk SiteReady
  DecimalRuntimeFrame DecimalHeapReturn DecimalHeapStack DecimalBootJoin.
From stdpp.bitvector Require Import definitions.
Import Defs.
Open Scope Z.

Definition reload_boundary live rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = Ox"0000000000140000" /\
  register_lookup _PC rs = Ox"0000000000101A48" /\
  register_lookup R19 rs = Z_to_bv 64 (load 8 live 0x13fff0) /\
  register_lookup R20 rs = Z_to_bv 64 (load 8 live 0x13fff8) /\
  register_lookup R29 rs = Z_to_bv 64 (load 8 live 0x13ffe0) /\
  register_lookup R30 rs = Z_to_bv 64 (load 8 live 0x13ffe8).

Lemma reload_consistent live : exists rs, reload_boundary live rs.
Proof.
  destruct heap_return_inhabited as (s&R&E&S&_).
  exists (register_set R30 (Z_to_bv 64 (load 8 live 0x13ffe8))
    (register_set R29 (Z_to_bv 64 (load 8 live 0x13ffe0))
    (register_set R20 (Z_to_bv 64 (load 8 live 0x13fff8))
    (register_set R19 (Z_to_bv 64 (load 8 live 0x13fff0))
    (register_set _PC (Ox"0000000000101A48") s))))).
  split;[preserve_ready;exact R|]. unfold sp in S |- *. simplify_regs.
  split;[exact E|]. split;[exact S|]. repeat split.
Qed.

Lemma loaded_return live fp work rs :
  heap_slots live fp 0x1000e8 work 0x108000 ->
  reload_boundary live rs -> heap_restored rs.
Proof.
  intros (_&Link&_&Info) (R&E&S&P&_&X&_&L).
  rewrite Link in L. rewrite Info in X.
  exact (conj R (conj E (conj S (conj P (conj X L))))).
Qed.

Definition heap_continuation (post:regstate -> memory -> Prop) live :=
  (forall before, heap_return before -> post before live) /\
  forall fp work, heap_slots live fp 0x1000e8 work 0x108000 ->
    (exists rs, reload_boundary live rs) /\
    forall rs, reload_boundary live rs ->
      (exists before, heap_ret_instr rs before) /\
      forall before, heap_ret_instr rs before -> post before live.

Lemma extend_return (post:regstate -> memory -> Prop) live :
  (forall before, heap_return before -> post before live) ->
  heap_continuation post live.
Proof.
  intros All. split;[exact All|]. intros fp work Slots.
  split;[apply reload_consistent|]. intros rs Loaded.
  destruct (return_from_heap rs (loaded_return _ _ _ _ Slots Loaded)) as (Run&Each).
  split;[exact Run|]. intros before Ret. exact (All before (Each before Ret)).
Qed.
Print Assumptions reload_consistent.
Print Assumptions extend_return.
