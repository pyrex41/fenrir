Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Application.
Require Loaded.
Definition console_word n : mword 32 := Z_to_bv 32
  (List.nth n (cons 0xaa0103e2 (cons 0xaa0003e1 (cons 0xd2800020 (cons 0x140001b8 nil)))) 0).

Lemma console_loaded :
  fetch Loaded.console = Some (console_word 0) /\
  fetch (Loaded.console+4) = Some (console_word 1) /\
  fetch (Loaded.console+8) = Some (console_word 2) /\
  fetch (Loaded.console+12) = Some (console_word 3).
Proof. vm_compute. repeat split. Qed.

Definition move_argument d m :=
  undefined_bool tt >>= fun _ : bool =>
  undefined_LogicalOp tt >>= fun _ : LogicalOp =>
  DecodeShift ('b"00") >>= fun shift_type : ShiftType =>
  execute_aarch64_instrs_integer_logical_shiftedreg
    d 64 false m 31 LogicalOp_ORR false 0 shift_type.

Lemma console_length pc : __DecodeA64 pc (console_word 0) = SEE_guard 55 (move_argument 2 1).
Proof. replace (console_word 0) with (Ox"AA0103E2" : mword 32) by reflexivity. chain. Qed.
Lemma console_buffer pc : __DecodeA64 pc (console_word 1) = SEE_guard 55 (move_argument 1 0).
Proof. replace (console_word 1) with (Ox"AA0003E1" : mword 32) by reflexivity. chain. Qed.
Lemma console_fd pc : __DecodeA64 pc (console_word 2) =
  SEE_guard 698 (undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
   execute_aarch64_instrs_integer_ins_ext_insert_movewide 0 64 (Ox"0001") MoveWideOp_Z 0).
Proof. replace (console_word 2) with (Ox"D2800020" : mword 32) by reflexivity. chain. Qed.
Lemma console_jump pc : __DecodeA64 pc (console_word 3) =
  SEE_guard 67 (execute_aarch64_instrs_branch_unconditional_immediate
    BranchType_DIR (Ox"00000000000006E0")).
Proof. replace (console_word 3) with (Ox"140001B8" : mword 32) by reflexivity. chain. Qed.
Print Assumptions console_loaded.
Print Assumptions console_length.
Print Assumptions console_buffer.
Print Assumptions console_fd.
Print Assumptions console_jump.
