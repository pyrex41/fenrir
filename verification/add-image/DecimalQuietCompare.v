(* Local projection of the executed strncmp instructions. Only Z is live
   across flag updates. Unsupported instructions and out-of-window loads
   fail. All offsets and branch destinations are in bytes. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes ArgumentBytes CompareOption
  DecimalQuietCopy DecimalOptionMatch.
Require DecimalLoaded DecimalProcess.
Open Scope Z_scope.

Record regs := Regs {
  pc:Z; x0:Z; x1:Z; x2:Z; x3:Z; x4:Z; x5:Z; x6:Z; x7:Z; zero:bool
}.
Definition start := Regs 0x101980 arg_base quiet_copy_address 13 0 0 0 0 0 false.
Definition u64 z := z mod (2^64).
Definition octet (xs:list Z) base addr :=
  if (base <=? addr) then nth_error xs (Z.to_nat (addr-base)) else None.

Definition step (left right:list Z) w s :=
  let '(Regs p a b c d e f g h z) := s in
  let q := p+4 in
  let jump t := Some (Regs t a b c d e f g h z) in
  let flags k := Some (Regs q a b c d e f g h k) in
  if w =? 0xb4000262 then jump (if c =? 0 then p+76 else q)
  else if w =? 0x39400004 then
    option_map (fun v => Regs q a b c d v f g h z) (octet left arg_base a)
  else if w =? 0xd1000447 then Some (Regs q a b c d e f g (u64 (c-1)) z)
  else if w =? 0xaa0103e2 then Some (Regs q a b b d e f g h z)
  else if w =? 0x350000a4 then jump (if e =? 0 then q else p+20)
  else if w =? 0x38401c04 then
    option_map (fun v => Regs q (a+1) b c d v f g h z) (octet left arg_base (a+1))
  else if w =? 0x340001c4 then jump (if e =? 0 then p+56 else q)
  else if w =? 0xaa0603e2 then Some (Regs q a b g d e f g h z)
  else if w =? 0x39400045 then
    option_map (fun v => Regs q a b c d e v g h z) (octet right quiet_copy_address c)
  else if w =? 0xcb020023 then Some (Regs q a b c (u64 (b-c)) e f g h z)
  else if w =? 0x8b070063 then Some (Regs q a b c (u64 (d+h)) e f g h z)
  else if w =? 0x91000446 then Some (Regs q a b c d e f (c+1) h z)
  else if w =? 0x710000bf then flags (f =? 0)
  else if w =? 0x7a4410a0 then flags (if z then false else f =? e)
  else if w =? 0xfa400864 then flags (if z then d =? 0 else true)
  else if w =? 0x54fffec1 then jump (if z then q else p-40)
  else if w =? 0x4b050080 then Some (Regs q ((e-f) mod 2^32) b c d e f g h z)
  else if w =? 0xd65f03c0 then jump 0x101e78
  else None.

Fixpoint run (fuel:nat) words left right s :=
  match fuel with
  | O => Some s
  | S k =>
    if ((0x101980 <=? pc s) && ((pc s - 0x101980) mod 4 =? 0))%bool then
      match nth_error words (Z.to_nat ((pc s - 0x101980)/4)) with
      | Some w => match step left right w s with
                  | Some t => run k words left right t
                  | None => None end
      | None => None end
    else None
  end.

Definition compare_loaded (m:memory) :=
  match DecimalLoaded.code 0x101980 19 with
  | Some words =>
      option_map (fun s => (pc s,x0 s))
        (run 147 words (bytes m arg_base 13) (bytes m quiet_copy_address 13) start)
  | None => None end.

Theorem linked_compare x y : I64 x -> I64 y ->
  let m := copy_quiet (option_ram x y) in
  DecimalLoaded.read_at 5 0x101e74 4 = Some 0x97fffec3 /\
  compare_loaded m = Some (0x101e78,0) /\
  bounded_compare 13 m arg_base m quiet_copy_address = 0 /\
  m (arg_base+13) = 32.
Proof.
  intros X Y m. destruct (decimal_option_match x y X Y) as (_&Name&_&Cmp&Space).
  split;[vm_compute;reflexivity|]. split;[|now split].
  unfold compare_loaded,m. rewrite Name.
  rewrite (quiet_argument_prefix x y _ (copied_arguments x y X Y)).
  vm_compute. reflexivity.
Qed.
Print Assumptions linked_compare.
