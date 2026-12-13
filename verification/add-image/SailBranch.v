Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmDecode.
Require Import BuriArm.BuriArmSeq SailStep.
Require Image.
Import Defs.
Open Scope Z.

Definition vc_word : mword 32 := Z_to_bv 32 (List.nth 2 Image.body 0).
Theorem vc_decode pc :
  __DecodeA64 pc vc_word =
  SEE_guard 69
    (execute_aarch64_instrs_branch_conditional_cond ('b"0111") (Ox"0000000000000010")).
Proof. unfold vc_word. chain. Qed.

Lemma vc_reads_flag :
  ConditionHolds ('b"0111") =
  (undefined_bool tt >>= fun _ =>
   read_reg PSTATE >>= fun p =>
   returnM (negb (eq_vec (ProcState_V p) ('b"1")))).
Proof. reflexivity. Qed.
Print Assumptions vc_decode.
Print Assumptions vc_reads_flag.
