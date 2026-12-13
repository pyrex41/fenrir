Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds BuriArm.BuriArmPC.
Require Import SailCall SailArithmetic SailDecode SailStep SailSafety SailControls.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.

Lemma plus_zero (x:mword 64) : adds_sum x (Ox"0000000000000000") = x.
Proof.
  apply bv_eq. rewrite <- !word_unsigned, chez_0014_sum.
  change (uint (Ox"0000000000000000" : mword 64)) with 0.
  rewrite Z.add_0_r, word_unsigned. apply Z.mod_small.
  apply (bv_unsigned_in_range 64 x).
Qed.

Definition snapped rs :=
  register_set R9 (register_lookup SP_EL0 rs) (register_set SEE 18 rs).

Ltac finish_snap rs :=
  rewrite ?subrange_full_64, ?zero_extend_64;
    change (register_set R9 (adds_sum (register_lookup SP_EL0 rs) (Ox"0000000000000000")) (register_set SEE 18 rs) = snapped rs); rewrite plus_zero; reflexivity.

Lemma snap_model pc rs rs' u :
  Z.ltb (register_lookup SEE rs) 18 = true ->
  eq_vec (ProcState_SP (register_lookup PSTATE rs)) ('b"0") = true ->
  (sexec rs (__DecodeA64 pc (at_body 0)) rs' u <-> rs' = snapped rs /\ u = tt).
Proof.
  intros G SP. rewrite snap. unfold addi.
  split.
  - intro H. sx_bwd H. destruct H as [-> ->]. split; [finish_snap rs|reflexivity].
  - intros [-> ->]. eapply sexec_eq; [sx_fwd|finish_snap rs].
Qed.

Lemma first_read A rs (m:Mon A) :
  safe rs m ->
  match m with
  | Interface.Next (Interface.RegRead r _) k => safe rs (k (register_lookup r rs))
  | _ => True end.
Proof. intro H. destruct H;auto. Qed.

Lemma see_snap rs : register_lookup SEE (pc_next (snapped rs)) = 18.
Proof.
  unfold pc_next, snapped. repeat rewrite irrelevant_register_set by reflexivity.
  rewrite register_lookup_set. reflexivity.
Qed.

Definition checked_add see : M unit :=
  if Z.ltb see 15 then
    write_reg SEE 15 >>
    execute_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg
        0 64 0 1 true 0 ShiftType_LSL false
  else throw (Error_Undefined tt).

Theorem missing_reset rs s :
  Z.ltb (register_lookup SEE rs) 18 = true ->
  eq_vec (ProcState_SP (register_lookup PSTATE rs)) ('b"0") = true ->
  sexec rs (__DecodeA64 Image.entry (at_body 0)) s tt ->
  ~ safe (pc_next s) (__DecodeA64 (Image.entry+4) fen_word).
Proof.
  intros G SP A B. apply (snap_model _ _ _ _ G SP) in A.
  destruct A as [-> _]. rewrite fenrir_decode in B. apply first_read in B.
  change (safe (pc_next (snapped rs))
    (checked_add (register_lookup SEE (pc_next (snapped rs))))) in B.
  rewrite see_snap in B.
  change (safe (pc_next (snapped rs)) (throw (Error_Undefined tt) : M unit)) in B.
  exact (reject_fault _ B).
Qed.

(* The sequential register relation alone accepts a response to an
   exception. This is why we prove safety separately. *)
Lemma permissive rs pc :
  sexec (pc_next (snapped rs)) (__DecodeA64 pc fen_word)
        (pc_next (snapped rs)) tt.
Proof.
  rewrite fenrir_decode. apply SRead.
  change (sexec (pc_next (snapped rs))
    (checked_add (register_lookup SEE (pc_next (snapped rs))))
    (pc_next (snapped rs)) tt).
  rewrite see_snap.
  change (sexec (pc_next (snapped rs)) (throw (Error_Undefined tt) : M unit)
          (pc_next (snapped rs)) tt).
  eapply SOther with (v:=tt); [reflexivity|apply SRet].
Qed.

Definition reset rs := register_set SEE (-1) rs.
Theorem restarted pc rs s u :
  sexec (reset rs) (__DecodeA64 pc fen_word) s u <->
  s = final_regs (reset rs) /\ u = tt.
Proof.
  apply adds_model. unfold reset. rewrite register_lookup_set. reflexivity.
Qed.
Lemma safe_after_reset pc rs : safe (reset rs) (__DecodeA64 pc fen_word).
Proof.
  apply add_safe. unfold reset. rewrite register_lookup_set. reflexivity.
Qed.
Print Assumptions safe_after_reset.
Print Assumptions plus_zero.
Print Assumptions snap_model.
Print Assumptions missing_reset.
Print Assumptions permissive.
Print Assumptions restarted.
