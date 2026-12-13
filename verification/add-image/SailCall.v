(* Every other encoding in fenrir_entry and fen_set_location. The ADDS and
   B.VC trees are proved in SailDecode and SailBranch respectively. *)
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmDecode.
Require Image.
Import Defs.
Open Scope Z.

Definition at_body n : mword 32 := Z_to_bv 32 (List.nth n Image.body 0).
Definition at_setter n : mword 32 := Z_to_bv 32 (List.nth n Image.helper 0).

Definition addi d imm n :=
  (undefined_bitvector (__id 64) >>= fun _ : bits 64 =>
   execute_aarch64_instrs_integer_arithmetic_add_sub_immediate d 64 imm n false false).
Definition status imm :=
  (undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
   execute_aarch64_instrs_integer_ins_ext_insert_movewide 1 64 imm MoveWideOp_Z 0).
Definition page d imm :=
  (undefined_bitvector 64 >>= fun _ : bits 64 =>
   execute_aarch64_instrs_integer_arithmetic_address_pc_rel d imm true).

Theorem snap pc :
  __DecodeA64 pc (at_body 0) = SEE_guard 18 (addi 9 (Ox"0000000000000000") 31).
Proof. unfold at_body. chain. Qed.
Theorem restore pc :
  __DecodeA64 pc (at_body 3) = SEE_guard 18 (addi 31 (Ox"0000000000000000") 9).
Proof. unfold at_body. chain. Qed.
Theorem set_one pc :
  __DecodeA64 pc (at_body 4) = SEE_guard 698 (status (Ox"0001")).
Proof. unfold at_body. chain. Qed.
Theorem to_reporter pc :
  __DecodeA64 pc (at_body 5) =
  SEE_guard 67 (execute_aarch64_instrs_branch_unconditional_immediate
                    BranchType_DIR (Ox"000000000000000C")).
Proof. unfold at_body. chain. Qed.
Theorem set_zero pc :
  __DecodeA64 pc (at_body 6) = SEE_guard 698 (status (Ox"0000")).
Proof. unfold at_body. chain. Qed.

Definition ret_tree : M unit := undefined_BranchType tt >>= fun _ : BranchType =>
  execute_aarch64_instrs_branch_unconditional_register BranchType_RET 0 30 false false true.
Theorem returns pc :
  __DecodeA64 pc (at_body 7) = SEE_guard 94 ret_tree /\
  __DecodeA64 pc (at_body 13) = SEE_guard 94 ret_tree /\
  __DecodeA64 pc (at_setter 2) = SEE_guard 94 ret_tree.
Proof. split; [exact (sbcl_0210_decode pc)|split;exact (sbcl_0210_decode pc)]. Qed.

Theorem push_pair pc :
  __DecodeA64 pc (at_body 8) =
  SEE_guard 616 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_STORE 31 false (Ox"FFFFFFFFFFFFFFF0") false false false 1 30 true false true).
Proof. unfold at_body. chain. Qed.
Theorem source_page pc :
  __DecodeA64 pc (at_body 9) = SEE_guard 35 (page 0 (Ox"0000000000000000")).
Proof. unfold at_body. chain. Qed.
Theorem source_lo pc :
  __DecodeA64 pc (at_body 10) = SEE_guard 18 (addi 0 (Ox"0000000000000B08") 0).
Proof. unfold at_body. chain. Qed.
Theorem call_setter pc :
  __DecodeA64 pc (at_body 11) =
  SEE_guard 68 (execute_aarch64_instrs_branch_unconditional_immediate
                  BranchType_DIRCALL (Ox"0000000000000EF0")).
Proof. unfold at_body. chain. Qed.
Theorem pop_pair pc :
  __DecodeA64 pc (at_body 12) =
  SEE_guard 609 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_LOAD 31 false (Ox"0000000000000010") true false false 1 30 true false true).
Proof. unfold at_body. chain. Qed.
Theorem global_page pc :
  __DecodeA64 pc (at_setter 0) = SEE_guard 35 (page 1 (Ox"0000000000005000")).
Proof. unfold at_setter. chain. Qed.
Theorem save_location pc :
  __DecodeA64 pc (at_setter 1) =
  SEE_guard 648
    (undefined_MemOp tt >>= fun _ : MemOp =>
     undefined_bool tt >>= fun _ : bool =>
     undefined_Constraint tt >>= fun _ : Constraint =>
     execute_aarch64_instrs_memory_single_general_immediate_signed_post_idx
       64 MemOp_STORE 1 false (Ox"0000000000000058") false 64 false false 0 true false false).
Proof. unfold at_setter. chain. Qed.
Print Assumptions snap.
Print Assumptions restore.
Print Assumptions set_one.
Print Assumptions to_reporter.
Print Assumptions set_zero.
Print Assumptions returns.
Print Assumptions push_pair.
Print Assumptions source_page.
Print Assumptions source_lo.
Print Assumptions call_setter.
Print Assumptions pop_pair.
Print Assumptions global_page.
Print Assumptions save_location.
