(* Exact heap frame instructions, including the offset pair with no
   writeback and the different pre/post indexed stack adjustments. *)
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmDecode SailCall.
Require DecimalLoaded.
Import Defs.
Open Scope Z.

Definition heap_push : mword 32 := Ox"A9BE7BFD".
Definition heap_save : mword 32 := Ox"A90153F3".
Definition heap_load : mword 32 := Ox"A94153F3".
Definition heap_pop : mword 32 := Ox"A8C27BFD".

Theorem heap_pair_words :
  option_map (Z_to_bv 32) (DecimalLoaded.read_at 5 0x101a00 4) = Some heap_push /\
  option_map (Z_to_bv 32) (DecimalLoaded.read_at 5 0x101a10 4) = Some heap_save /\
  option_map (Z_to_bv 32) (DecimalLoaded.read_at 5 0x101a40 4) = Some heap_load /\
  option_map (Z_to_bv 32) (DecimalLoaded.read_at 5 0x101a44 4) = Some heap_pop.
Proof. vm_compute. repeat split. Qed.

Theorem heap_push_decode pc :
  __DecodeA64 pc heap_push =
  SEE_guard 616 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_STORE 31 false (Ox"FFFFFFFFFFFFFFE0") false false false 29 30 true false true).
Proof. unfold heap_push. chain. Qed.

Theorem heap_save_decode pc :
  __DecodeA64 pc heap_save =
  SEE_guard 617 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_STORE 31 false (Ox"0000000000000010") false false false 19 20 false false false).
Proof. unfold heap_save. chain. Qed.

Theorem heap_load_decode pc :
  __DecodeA64 pc heap_load =
  SEE_guard 611 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_LOAD 31 false (Ox"0000000000000010") false false false 19 20 false false false).
Proof. unfold heap_load. chain. Qed.

Theorem heap_pop_decode pc :
  __DecodeA64 pc heap_pop =
  SEE_guard 609 (execute_aarch64_instrs_memory_pair_general_post_idx
    64 MemOp_LOAD 31 false (Ox"0000000000000020") true false false 29 30 true false true).
Proof. unfold heap_pop. chain. Qed.
Print Assumptions heap_pair_words.
Print Assumptions heap_push_decode.
Print Assumptions heap_save_decode.
Print Assumptions heap_load_decode.
Print Assumptions heap_pop_decode.
