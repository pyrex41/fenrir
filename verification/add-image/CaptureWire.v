(* Fenrir capture v1. Prefix/suffix discipline adapted from meta-spec
   shen-hol/Certificate.v and Decoder.v. The domain is this capture's
   octet names and strings, signed one-byte literals, booleans and pairs. *)
Require Import Link Raw Capture.
Open Scope N_scope.
Definition packet := list N.
Definition header : packet := [70;75;76;1].
Fixpoint emit_raw (v:value) (tail:packet) : packet :=
  match v with
  | VNil => 0::tail
  | VCons a b => 1::emit_raw a (emit_raw b tail)
  | VSym s => 2::N.of_nat (List.length s)::(s ++ tail)%list
  | VStr s => 3::N.of_nat (List.length s)::(s ++ tail)%list
  | VBool false => 4::tail
  | VBool true => 5::tail
  | VNum (NInt z) => if Z.leb (-128)%Z z then 6::Z.to_N (z+128)%Z::tail else 256::tail
  | _ => 256::tail
  end.

Definition read_text (ctor:list N -> value) (n:N) (xs:packet) :=
  let k := N.to_nat n in
  let s := List.firstn k xs in
  if Nat.eqb (List.length s) k then Some (ctor s,List.skipn k xs) else None.

Fixpoint read_raw (fuel:nat) (xs:packet) : option (value * packet) :=
  match fuel,xs with
  | O,_ => None
  | S k,1::rest =>
    match read_raw k rest with
    | Some (a,r) => match read_raw k r with
                    | Some (b,t) => Some (VCons a b,t)
                    | None => None end
    | None => None end
  | _,0::t => Some (VNil,t)
  | _,2::n::t => read_text VSym n t
  | _,3::n::t => read_text VStr n t
  | _,4::t => Some (VBool false,t)
  | _,5::t => Some (VBool true,t)
  | _,6::n::t => Some (VNum (NInt (Z.of_N n - 128)%Z),t)
  | _,_ => None
  end.

Definition decode_capture (xs:packet) :=
  if forallb (fun b => b <=? 255) xs then
    match xs with
    | 70::75::76::1::payload =>
      match read_raw 512%nat payload with
      | Some (v,[]) => Some v
      | _ => None end
    | _ => None end
  else None.
Definition bundle := VCons (values raw_base) (values raw_extra).
Definition frozen := (header ++ emit_raw bundle [])%list.
Example driver_suffix tail :
  read_raw 64%nat (emit_raw extra0 tail) = Some (extra0,tail).
Proof. reflexivity. Qed.
Example roundtrip_store : decode_capture frozen = Some bundle.
Proof. vm_compute. reflexivity. Qed.
Print Assumptions driver_suffix.
Print Assumptions roundtrip_store.

(* Bind to the expected bytes independently of the input. *)
Definition accept_store (xs:packet) := if list_eq_dec N.eq_dec xs frozen then true else false.

Theorem accepted_store xs :
  accept_store xs = true ->
  decode_capture xs = Some (VCons (values raw_base) (values raw_extra)) /\
  (map resolve raw_base ++ map (@Some (name*fundef)) builtins ++ map resolve raw_extra)%list =
    map (@Some (name*fundef)) (gfuns linked).
Proof.
  unfold accept_store. destruct (list_eq_dec N.eq_dec xs frozen) as [->|H].
  - intro. split; [exact roundtrip_store|exact (proj2 (proj2 capture_exact))].
  - discriminate.
Qed.

Theorem exact_packet xs : accept_store xs = true <-> xs = frozen.
Proof.
  unfold accept_store. destruct (list_eq_dec N.eq_dec xs frozen); intuition congruence.
Qed.

Example trailing_driver : decode_capture (header ++ emit_raw extra0 [0])%list = None.
Proof. vm_compute. reflexivity. Qed.
Example truncated_symbol : decode_capture [70;75;76;1;2;2;97] = None.
Proof. reflexivity. Qed.
Example future_version : decode_capture [70;75;76;2;0] = None.
Proof. reflexivity. Qed.
Example invalid_octet : decode_capture [70;75;76;1;2;1;256] = None.
Proof. reflexivity. Qed.
Print Assumptions accepted_store.
Print Assumptions exact_packet.

Fixpoint install_defs (v:value) (tail:list (name*fundef)) :=
  match v with
  | VNil => Some tail
  | VCons d ds =>
    match resolve d,install_defs ds tail with
    | Some f,Some rest => Some (f::rest)
    | _,_ => None end
  | _ => None end.

Definition restore_capture xs :=
  match decode_capture xs with
  | Some (VCons base extra) =>
    match install_defs extra [] with
    | Some suffix =>
      match install_defs base (builtins ++ suffix)%list with
      | Some fs => Some (Store [] [] fs)
      | _ => None end
    | _ => None end
  | _ => None end.

Theorem restore_exact xs : accept_store xs = true -> restore_capture xs = Some linked.
Proof.
  intro A. unfold restore_capture. rewrite (proj1 (accepted_store _ A)).
  vm_compute. reflexivity.
Qed.
Print Assumptions restore_exact.
