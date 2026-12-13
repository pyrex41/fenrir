(* Sequential register-file interpretation from BuriArmSeq. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9.
Require Import BuriArm.BuriArmAdds BuriArm.BuriArmSeq SailDecode SailArithmetic.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition final_regs (rs:regstate) :=
  let x := register_lookup R1 rs in
  let y := register_lookup R0 rs in
  let p := register_lookup PSTATE rs in
  register_set R0 (adds_sum x y)
    (register_set PSTATE (ps_NZCV x y p)
    (register_set PSTATE (ps_NZC x y p)
    (register_set PSTATE (ps_NZ x y p)
    (register_set PSTATE (ps_N x y p)
    (register_set SEE 15 rs))))).

Ltac finish_regs :=
  rewrite ?subrange_full_64, ?shiftl_0_64, ?zero_extend_64;
  reflexivity.

Theorem adds_model pc rs rs' a :
  Z.ltb (register_lookup SEE rs) 15 = true ->
  (sexec rs (__DecodeA64 pc fen_word) rs' a <-> rs' = final_regs rs /\ a = tt).
Proof.
  intro Hsee. rewrite fenrir_decode, fenrir_execute. unfold adds_x0_x1_x0.
  split.
  - intro H. sx_bwd H. destruct H as [-> ->]. split; [finish_regs|reflexivity].
  - intros [-> ->]. eapply sexec_eq; [sx_fwd|finish_regs].
Qed.

Theorem adds_observation pc rs rs' a :
  Z.ltb (register_lookup SEE rs) 15 = true ->
  sexec rs (__DecodeA64 pc fen_word) rs' a ->
  let x := sint (register_lookup R1 rs) in
  let y := sint (register_lookup R0 rs) in
  sint (register_lookup R0 rs') = AddFlag.low_signed (x+y) /\
  ProcState_V (register_lookup PSTATE rs') =
    (if AddFlag.overflow_bit x y then 'b"1" else 'b"0" : mword 1).
Proof.
  intros S A. apply (adds_model _ _ _ _ S) in A. destruct A as [-> ->].
  unfold final_regs. rewrite register_lookup_set.
  rewrite irrelevant_register_set by reflexivity. rewrite register_lookup_set.
  split; [apply signed_sum|apply sail_overflow].
Qed.
Print Assumptions adds_model.
Print Assumptions adds_observation.
