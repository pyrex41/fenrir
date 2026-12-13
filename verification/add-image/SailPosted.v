(* Fenrir checked addition. Inspect the actual eight-byte data event of
   the compiler's reporter, including the request fields and reply. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Import Defs.
Open Scope Z.

Definition physical a := FullAddress_address (AddressDescriptor_paddress a).
Definition ordinary_ram a :=
  eq_vec (subrange_vec_dec (physical a) (Z.sub (length_mword (physical a)) 1) 16)
    (ZeroExtend1 (Z.add (Z.sub (Z.sub 56 1) 16) 1) UART_BASE) = false.

Definition store_result a d (s:PhysMemRetStatus) : M unit :=
  if IsFault__2 s then HandleExternalWriteAbort s a 8 d else returnM tt.

Definition deliver a d (v:mword 64) : M unit :=
  PhysMemWrite a 8 d None v >>= store_result a d.

Inductive posted a d (v:mword 64) : Mon unit -> Prop :=
| Post (r:Interface.WriteReq.t 8%N) k :
    Interface.WriteReq.pa r = physical a ->
    Interface.WriteReq.va r = Some (AddressDescriptor_vaddress a) ->
    Interface.WriteReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.WriteReq.value r = v ->
    Interface.WriteReq.translation r = None ->
    Interface.WriteReq.tag r = None ->
    (forall b, k (inl b) = returnM tt) ->
    (forall e, k (inr e) = store_result a d (CreatePhysMemRetStatus e)) ->
    posted a d v (Interface.Next (Interface.MemWrite 8%N r) k).

Lemma deliver_event a d v : ordinary_ram a -> posted a d v (deliver a d v).
Proof.
  intro A. unfold deliver,PhysMemWrite. cbv zeta. unfold ordinary_ram,physical in A.
  rewrite A. apply Post; intros; reflexivity.
Qed.
Print Assumptions deliver_event.
