(* Specialize addressing and registers only. Keep the same Sail memory,
   descriptor, pair selection, endian and profiling operations. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmDecode
  SailCall SailTransfer DecimalHeapPairs.
Import Defs.
Open Scope Z.

Definition frame_transfer (saving indexed:bool) : M unit :=
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR (if saving then MemOp_STORE else MemOp_LOAD)
    false (neq_vec (ProcState_EL ps) EL0) indexed >>= fun d =>
  (CheckSPAlignment tt >> SP_read tt) >>= fun sp =>
  let p := if indexed then
             (if saving then add_vec sp (Ox"FFFFFFFFFFFFFFE0") else sp)
           else add_vec sp (Ox"0000000000000010") in
  let r := if indexed then 29 else 19 in
  let s := if indexed then 30 else 20 in
  (if saving then
     X_read r 64 >>= fun x => X_read s 64 >>= fun y => store_pair p d x y
   else
     and_boolM (HaveLSE2Ext tt) (returnM true) >>= fun pair =>
     load_pair p d pair >>= fun '(x,y) =>
     returnM (x,y) >>= fun '(a,b) => X_set r 64 a >> X_set s 64 b) >>
  (if indexed then
     returnM (if saving then p else add_vec p (Ox"0000000000000020")) >>= fun ptr => SP_set ptr
   else returnM tt) >>
  read_reg SPESampleInFlight >>= fun sample =>
  if sample then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Theorem frame_transfers pc :
  __DecodeA64 pc heap_push = SEE_guard 616 (frame_transfer true true) /\
  __DecodeA64 pc heap_save = SEE_guard 617 (frame_transfer true false) /\
  __DecodeA64 pc heap_load = SEE_guard 611 (frame_transfer false false) /\
  __DecodeA64 pc heap_pop = SEE_guard 609 (frame_transfer false true).
Proof.
  rewrite heap_push_decode,heap_save_decode,heap_load_decode,heap_pop_decode.
  repeat split.
Qed.
Print Assumptions frame_transfers.
