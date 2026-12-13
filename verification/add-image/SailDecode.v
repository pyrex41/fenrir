(* Exact decode and execution equations for Fenrir's linked ADDS X0,X1,X0.
   Extends Búri's Armv9.4 BuriArmAdds proof at revision 47491e21. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmAdds.
From stdpp.bitvector Require Import definitions tactics.
Require Image.
Import Defs.
Open Scope Z.

Definition fen_word : mword 32 := Z_to_bv 32 (List.nth 1 Image.body 0).
Lemma linked_encoding : fen_word = Ox"AB000020".
Proof. reflexivity. Qed.
Theorem fenrir_decode pc :
  __DecodeA64 pc fen_word =
  (read_reg SEE >>= fun see : Z =>
     if Z.ltb see 15 then
       write_reg SEE 15 >>
       execute_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg
         0 64 0 1 true 0 ShiftType_LSL false
     else throw (Error_Undefined tt)).
Proof.
  unfold __DecodeA64.
  repeat decide_guard.
  unfold __DecodeA64_DataProcReg.
  mstep.
  unfold decode_adds_addsub_shift_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg,
    DecodeShift.
  cbv zeta.
  mstep.
  reflexivity.
Qed.

(* The register-transfer program, written with the model's own primitives. *)
Definition adds_x0_x1_x0 : M unit :=
  undefined_bitvector 64 >>= fun _ =>
  read_reg R1 >>= fun a : mword 64 =>
  read_reg R0 >>= fun b : mword 64 =>
  undefined_bitvector 4 >>= fun _ =>
  undefined_bitvector 1 >>= fun _ =>
  let r := AddWithCarry (autocast (subrange_vec_dec a (64 - 1) 0) : mword 64)
                        (shiftl (autocast (subrange_vec_dec b (64 - 1) 0) : mword 64) 0)
                        ('b"0" : mword 1) in
  read_reg PSTATE >>= fun p0 =>
  write_reg PSTATE {[ p0 with ProcState_N := subrange_vec_dec (snd r) 3 3 ]} >>
  read_reg PSTATE >>= fun p1 =>
  write_reg PSTATE {[ p1 with ProcState_Z := subrange_vec_dec (snd r) 2 2 ]} >>
  read_reg PSTATE >>= fun p2 =>
  write_reg PSTATE {[ p2 with ProcState_C := subrange_vec_dec (snd r) 1 1 ]} >>
  read_reg PSTATE >>= fun p3 =>
  write_reg PSTATE {[ p3 with ProcState_V := subrange_vec_dec (snd r) 0 0 ]} >>
  write_reg R0 (zero_extend (fst r) 64).

Theorem fenrir_execute :
  execute_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg
    0 64 0 1 true 0 ShiftType_LSL false = adds_x0_x1_x0.
Proof.
  unfold execute_aarch64_instrs_integer_arithmetic_add_sub_shiftedreg, X_read,
    ShiftReg, X_set, __id, read_gpr, write_gpr, adds_x0_x1_x0.
  mstep.
  reflexivity.
Qed.

Print Assumptions fenrir_decode.
Print Assumptions fenrir_execute.
