(* Independently parse each unresolved definition as data. No EVar/ECall
   or binding decisions come from the syntax renderer on this path. *)
Require Import Link Raw.
Local Transparent linked.

Definition resolve raw :=
  match parse [] raw with
  | Some (EDefun f ps body) => Some (f,FUser ps body)
  | _ => None end.

Definition builtins := map (fun p => (t (prim_name p), FPrim p)) all_prims.

Theorem capture_exact :
  List.length raw_base = 38%nat /\ List.length raw_extra = 16%nat /\
  (map resolve raw_base ++ map (@Some (name*fundef)) builtins ++ map resolve raw_extra)%list =
    map (@Some (name*fundef)) (gfuns linked).
Proof. vm_compute. repeat split. Qed.
Print Assumptions capture_exact.
