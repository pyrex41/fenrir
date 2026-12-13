(* Specialize only the addressing, data and writeback fields. Retain the
   model's access descriptor, alignment, memory, endian and profiling effects. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmDecode SailCall.
Import Defs.
Open Scope Z.

Definition store_pair (p:mword 64) d (x y:mword 64) : M unit :=
  HaveLSE2Ext tt >>= fun pair =>
  if pair then
    undefined_bitvector 128 >>= fun _ =>
    BigEndian (AccessDescriptor_acctype d) >>= fun be =>
    Mem_set__1 p 16 d true
      (autocast (T:=mword)
        (if be then (autocast (T:=mword) (concat_vec x y) : mword 128)
               else (autocast (T:=mword) (concat_vec y x) : mword 128)))
  else
    Mem_set (add_vec_int p 0) 8 d (autocast (T:=mword) x) >>
    Mem_set (add_vec_int p 8) 8 d (autocast (T:=mword) y).

Definition push : M unit :=
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_STORE false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  (CheckSPAlignment tt >> SP_read tt) >>= fun sp =>
  let p := add_vec sp (Ox"FFFFFFFFFFFFFFF0") in
  (X_read 1 64 >>= fun x => X_read 30 64 >>= fun y => store_pair p d x y) >>
  (returnM p >>= fun ptr => SP_set ptr) >>
  read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Theorem push_transfer pc :
  __DecodeA64 pc (at_body 8) = SEE_guard 616 push.
Proof. rewrite push_pair. reflexivity. Qed.

Definition set_site : M unit :=
  undefined_MemOp tt >>= fun _ => undefined_bool tt >>= fun _ =>
  undefined_Constraint tt >>= fun _ =>
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_STORE false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  X_read 1 64 >>= fun base =>
  (X_read 0 64 >>= fun src =>
   Mem_set (add_vec base (Ox"0000000000000058")) 8 d (autocast (T:=mword) src)) >>
  returnM tt >> read_reg SPESampleInFlight >>= fun b =>
  if b then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Theorem site_transfer pc :
  __DecodeA64 pc (at_setter 1) = SEE_guard 648 set_site.
Proof. rewrite save_location. reflexivity. Qed.

Definition split_data (be:bool) (full:mword 128) : mword 64 * mword 64 :=
  let lo := (autocast (T:=mword) (subrange_vec_dec full 63 0) : mword 64) in
  let hi := (autocast (T:=mword) (subrange_vec_dec full 127 64) : mword 64) in
  if be then (hi,lo) else (lo,hi).

Definition load_pair (p:mword 64) d (pair:bool) : M (mword 64 * mword 64) :=
  if pair then
    autocast_m (T:=mword) (Mem_read__1 p 16 d true) >>= fun full : mword 128 =>
    BigEndian (AccessDescriptor_acctype d) >>= fun be =>
    let '(x,y) := split_data be full in returnM (x,y)
  else
    Mem_read (add_vec_int p 0) 8 d >>= fun x =>
    Mem_read (add_vec_int p 8) 8 d >>= fun y =>
    returnM ((autocast (T:=mword) x : mword 64),(autocast (T:=mword) y : mword 64)).

Definition pop : M unit :=
  undefined_bitvector 64 >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  undefined_bitvector (__id 64) >>= fun _ =>
  read_reg PSTATE >>= fun ps =>
  CreateAccDescGPR MemOp_LOAD false (neq_vec (ProcState_EL ps) EL0) true >>= fun d =>
  (CheckSPAlignment tt >> SP_read tt) >>= fun p =>
  (and_boolM (HaveLSE2Ext tt) (returnM true) >>= fun pair =>
   load_pair p d pair >>= fun '(x,y) =>
   returnM (x,y) >>= fun '(a,b) => X_set 1 64 a >> X_set 30 64 b) >>
  (returnM (add_vec p (Ox"0000000000000010")) >>= fun ptr => SP_set ptr) >>
  read_reg SPESampleInFlight >>= fun sample =>
  if sample then SPESampleGeneralPurposeLoadStore tt else returnM tt.

Theorem pop_transfer pc :
  __DecodeA64 pc (at_body 12) = SEE_guard 609 pop.
Proof. rewrite pop_pair. reflexivity. Qed.
Print Assumptions pop_transfer.
Print Assumptions push_transfer.
Print Assumptions site_transfer.
