(* ELF64 little endian. Recompute the nonempty PT_LOAD mappings from the
   complete executable. This is the initial memory promised by the loader.
   The SPT bootstrap still has to preserve the regions used by the guest. *)
Require Import Link Image Packed.
Open Scope Z_scope.

Definition byte_at (i:Z) : Z :=
  let page := nth (Z.to_nat (i/4096)) pages [] in
  let line := nth (Z.to_nat (i mod 4096 / 128)) page [] in
  let word := nth (Z.to_nat (i mod 128 / 8)) line 0 in
  Z.shiftr word (8 * (i mod 8)) mod 256.

Fixpoint little (n:nat) (i:Z) :=
  match n with
  | O => 0
  | S k => byte_at i + 256 * little k (i+1)
  end.

Record region := Region { perm:Z; offset:Z; base:Z; filesz:Z; memsz:Z; align:Z }.
Fixpoint phdr (p:Z) (n:nat) : list region :=
  match n with
  | O => []
  | S k =>
    let rest := phdr (p+little 2 54) k in
    let size := little 8 (p+40) in
    if ((little 4 p =? 1) && (0 <? size))%bool then
      Region (little 4 (p+4)) (little 8 (p+8)) (little 8 (p+16))
             (little 8 (p+32)) size (little 8 (p+48)) :: rest
    else rest
  end.

Definition loads := phdr (little 8 32) (Z.to_nat (little 2 56)).
Theorem headers :
  image_length = 98808 /\ little 7 0 = 0x010102464c457f /\
  little 2 16 = 2 /\ little 2 18 = 183 /\ little 4 20 = 1 /\
  little 8 24 = 0x100020 /\ little 8 32 = 64 /\ little 2 54 = 56 /\ little 2 56 = 9 /\
  loads = [Region 5 4096 1048576 25560 25560 4096;
           Region 6 32768 1077248 216 216 4096;
           Region 6 0 1081344 0 82064 4096].
Proof. vm_compute. repeat split. Qed.

Definition mapped (r:region) p := base r <= p < base r + memsz r.
Theorem layout :
  Forall (fun r => 0 <= offset r /\ 0 <= filesz r <= memsz r /\
    offset r + filesz r <= image_length /\ base r mod align r = offset r mod align r /\
    0 <= base r /\ base r + memsz r <= 2^64 /\ (perm r = 5 \/ perm r = 6)) loads /\
  forall r s p, In r loads -> In s loads -> mapped r p -> mapped s p -> r = s.
Proof.
  destruct headers as [_ [_ [_ [_ [_ [_ [_ [_ [_ E]]]]]]]]]. rewrite E.
  split.
  - apply Forall_forall. intros r R. cbn in R.
    destruct R as [<-|[<-|[<-|[]]]]; cbn; unfold image_length; intuition lia.
  - intros r s p R S. cbn in R,S. unfold mapped.
    destruct R as [<-|[<-|[<-|[]]]], S as [<-|[<-|[<-|[]]]]; cbn; intuition lia.
Qed.

Fixpoint load_byte (rs:list region) (addr:Z) : option (Z*Z) :=
  match rs with
  | [] => None
  | r::rest =>
    let i := addr - base r in
    if ((0 <=? i) && (i <? memsz r))%bool then
      Some (perm r, if i <? filesz r then byte_at (offset r + i) else 0)
    else load_byte rest addr
  end.

Fixpoint read_at (flags p:Z) (n:nat) : option Z :=
  match n with
  | O => Some 0
  | S k =>
    match load_byte loads p,read_at flags (p+1) k with
    | Some (f,b),Some rest => if f =? flags then Some (b + 256*rest) else None
    | _,_ => None end
  end.

Fixpoint read_many (width:nat) (p:Z) (n:nat) : option (list Z) :=
  match n with
  | O => Some []
  | S k =>
    match read_at 5 p width, read_many width (p+Z.of_nat width) k with
    | Some w,Some rest => Some (w::rest)
    | _,_ => None end
  end.

Definition code p n := read_many 4 p n.
Definition app := 0x1029f8.
Definition console := 0x1022a0.
Definition syscall := 0x10298c.
Definition prefix := [116;114;97;112;58;32;79;118;101;114;102;108;111;119;10].
Theorem linked_memory :
  code entry 14 = Some body /\ code setter 3 = Some helper /\
  read_many 1 message (List.length site_bytes) = Some site_bytes /\
  read_many 1 (app+196) 15 = Some prefix /\
  read_at 6 slot 8 = Some 0 /\ slot mod 8 = 0 /\
  code console 4 = Some [0xaa0103e2;0xaa0003e1;0xd2800020;0x140001b8] /\
  code syscall 3 = Some [0xd2800808;0xd4000001;0xd65f03c0].
Proof. vm_compute. repeat split. Qed.
Print Assumptions headers.
Print Assumptions layout.
Print Assumptions linked_memory.
