(* Quiet process exit. This is a register slice of the linked code, ending
   at SVC with x8=94. It retains all stores, invalidates any overwritten
   spill and fails on an unsupported instruction, read or write. *)
Require Import Link Image Call Loaded.
Open Scope Z_scope.

Definition area off width := ((-640 <=? off) && (off+width <=? 0))%bool.
Definition spill := (Z * Z * option Z)%type.

Fixpoint reload p (mem:list spill) : option Z :=
  match mem with
  | [] => None
  | (a,n,v)::rest =>
    if ((p+8 <=? a) || (a+n <=? p))%bool then reload p rest
    else if ((a =? p) && (n =? 8))%bool then v else None
  end.

Record state := Spt {
  ip:Z; depth:Z; r0:Z; r8:Z; r9:Z; r19:Z; r30:Z; carry:bool; spills:list spill
}.

Definition save s a n v :=
  let '(Spt p d x g h y r f mem) := s in
  if area a n then Some (Spt p d x g h y r f ((a,n,v)::mem)) else None.

Definition save_lr s :=
  match save s (depth s) 8 None with
  | Some t => save t (depth t+8) 8 (Some (r30 t))
  | None => None end.

Definition narrow x := x mod 2^32.

Definition execute_word (level:Z) (s:state) w :=
  let '(Spt p d x g h y r f mem) := s in
  let q := p+4 in
  let next := Spt q d x g h y r f mem in
  match w with
  | 0xa9be7bfd => save_lr (Spt q (d-32) x g h y r f mem)
  | 0xa9bf7bfd => save_lr (Spt q (d-16) x g h y r f mem)
  | 0x2a0003e2 | 0x90000021 | 0x910003fd | 0x910e0021 | 0xd2800001 => Some next
  | 0xf9000bf3 => save next (d+16) 8 (Some y)
  | 0x2a0003f3 => Some (Spt q d x g h (narrow x) r f mem)
  | 0x52800040 => Some (Spt q d 2 g h y r f mem)
  | 0x2a1303e0 => Some (Spt q d (narrow y) g h y r f mem)
  | 0xd10983ff => Some (Spt q (d-608) x g h y r f mem)
  | 0xd0000028 => Some (Spt q d x (page p w) h y r f mem)
  | 0x910803e9 => Some (Spt q d x g (d+512) y r f mem)
  | 0xa9007bfd => save_lr next
  | 0xb9406908 => if g+104 =? 0x107068 then Some (Spt q d x (narrow level) h y r f mem) else None
  | 0xa90153f3 =>
    match save next (d+16) 8 (Some y) with
    | Some t => save t (d+24) 8 None
    | None => None end
  | 0x52800013 => Some (Spt q d x g h 0 r f mem)
  | 0x3d807fe4 => save next (d+496) 16 None
  | 0xad0d87e0 => save next (d+432) 32 None
  | 0xad0e8fe2 => save next (d+464) 32 None
  | 0xad001925 => save next h 32 None
  | 0x3d800927 => save next (h+32) 16 None
  | 0x9108c3e9 => Some (Spt q d x g (d+560) y r f mem)
  | 0xa9000d22 => save next h 16 None
  | 0xa9011524 => save next (h+16) 16 None
  | 0xf9012be6 => save next (d+592) 8 None
  | 0xf9012fe7 => save next (d+600) 8 None
  | 0x6b00011f => Some (Spt q d x g h y r (narrow x <=? narrow g) mem)
  | 0x540000c2 => Some (Spt (if f then p+24 else q) d x g h y r f mem)
  | 0xa9407bfd =>
    match reload (d+8) mem with
    | Some resume => Some (Spt q d x g h y resume f mem)
    | None => None end
  | 0xa94153f3 =>
    match reload (d+16) mem with
    | Some caller_y => Some (Spt q d x g h caller_y r f mem)
    | None => None end
  | 0x910983ff => Some (Spt q (d+608) x g h y r f mem)
  | 0x93407c00 => Some (Spt q d (signed (2^32) (narrow x)) g h y r f mem)
  | 0xd2800bc8 => Some (Spt q d x 94 h y r f mem)
  | _ => match decode p w with
         | Call target => Some (Spt target d x g h y q f mem)
         | ReturnLR => Some (Spt r d x g h y r f mem)
         | _ => None end
  end.

Fixpoint exit_run fuel level s : option state :=
  match fuel with
  | O => None
  | S k =>
    match read_at 5 (ip s) 4 with
    | Some 0xd4000001 => if r8 s =? 94 then Some s else None
    | Some word =>
      match execute_word level s word with
      | Some t => exit_run k level t
      | None => None end
    | None => None end
  end.

Definition boot_exit level status := exit_run 48 level (Spt 0x1000f0 0 status 0 0 0 0 false []).
Definition exit_observation level status :=
  match boot_exit level status with
  | Some s => Some (ip s,r8 s,r0 s,depth s,
      forallb (fun '(a,n,_) => area a n) (spills s))
  | None => None end.

Theorem quiet_exit status :
  status = 0 \/ status = 1 ->
  exit_observation 0 status = Some (0x1029c4,94,status,-48,true).
Proof. intros [->| ->];vm_compute;reflexivity. Qed.

(* The image starts at log level 2. The startup option must establish
   the level used above before any inference about the exit is valid. *)
Theorem quiet_required :
  read_at 6 0x107068 4 = Some 2 /\ boot_exit 2 0 = None /\
  read_many 1 0x1053d0 13 = Some (map Z.of_N (t "--solo5:quiet")) /\
  code 0x101ea8 2 = Some [0x52800000;0x97ffffb5] /\
  decode 0x101eac 0x97ffffb5 = Call 0x101d80 /\
  code 0x101d80 3 = Some [0xd0000021;0xb9006820;0xd65f03c0] /\
  page 0x101d80 0xd0000021 + 104 = 0x107068.
Proof. vm_compute. repeat split. Qed.
Print Assumptions quiet_exit.
Print Assumptions quiet_required.
