(* Aligned 64-bit operations of the checked-add wrapper. Show which
   operations reach the model's single-access functions. This stops
   before the address translation and memory implementation. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailReadOnly SailPrefix.
Import Defs.
Open Scope Z.

Definition single_read p d :=
  AArch64_MemSingle_read__1 p 8 d true false >>= fun value =>
    BigEndian AccessType_GPR >>= fun be =>
    returnM (if be then reverse_endianness value else value).

Definition single_write p d (v:mword 64) :=
  AArch64_MemSingle_set__1 p 8 d true false v.

Lemma read_dispatch rs p d :
  AccessDescriptor_acctype d = AccessType_GPR ->
  IsAligned__1 p 8 = true ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false ->
  reaches rs (single_read p d) (Mem_read p 8 d).
Proof.
  intros D A L. change (reaches rs (single_read p d) (Mem_read__2 p 8 d false false)).
  unfold Mem_read__2. cbv zeta iota. rewrite A,D.
  eapply reaches_bind; [apply undef_constraint|]. intros c _.
  eapply reaches_bind; [apply undef_word|]. intros w _.
  apply Consult. rewrite L. apply Here.
Qed.

Lemma write_dispatch rs p d (v:mword 64) :
  AccessDescriptor_acctype d = AccessType_GPR ->
  IsAligned__1 p 8 = true ->
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false ->
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) ->
  reaches rs (single_write p d v) (Mem_set p 8 d v).
Proof.
  intros D A L E. unfold Mem_set,Mem_set__2. cbv zeta iota. rewrite A,D.
  eapply reaches_bind; [apply undef_constraint|]. intros c _.
  eapply reaches_bind; [apply undef_flag|]. intros f _.
  eapply reaches_bind with (P:=fun b => b = false); [apply Returns;reflexivity|]. intros a ->.
  eapply reaches_bind; [exact E|]. intros b ->.
  apply Consult. rewrite L. apply Here.
Qed.
Print Assumptions read_dispatch.
Print Assumptions write_dispatch.
