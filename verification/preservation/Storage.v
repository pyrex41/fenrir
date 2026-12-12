(* Non-nullary RC constructors with up to eight fields. A common size class
   must have enough physical storage for either field vector. This does not
   grant uniqueness or permission to consume an alias. *)
Require Import SideTerms Bounds.
Open Scope nat_scope.
Definition slot_class (n : nat) : nat :=
  match n with 1 | 2 => 0 | 3 | 4 => 1 | 5 => 2 | _ => 3 end.
Open Scope Z_scope.
Definition capacity c := nth c abi_fields 0.
Definition bytes_at c := nth c abi_bytes 0.

Section Storage.
Variable P : profile.
Hypothesis stack : stack_limit P = None.
Ltac val := apply literal;reflexivity.
Ltac cmp := eapply call2; [exact stack|val|val|
  first [apply le_ok;apply builtins|apply eq_ok;apply builtins]].
Ltac choose_class :=
  lazymatch goal with
  | |- runs _ _ _ (EIf _ _ _) _ =>
    first [eapply branch with (test:=true); [exact stack|cmp|]|
           eapply branch with (test:=false); [exact stack|cmp|]]; cbn iota; choose_class
  | _ => val
  end.
Ltac lookup_class :=
  first [solve [eapply select_case; [exact stack|cmp|val]]|
         eapply skip_case; [exact stack|cmp|lookup_class]].

Theorem storage_table n : (1 <= n <= 8)%nat ->
  let c := slot_class n in
  invokes P side_store classify_name [int (Z.of_nat n)] (int (Z.of_nat c)) /\
  invokes P side_store slots_name [int (Z.of_nat c)] (int (capacity c)) /\
  invokes P side_store byte_size_name [int (Z.of_nat c)] (int (bytes_at c)) /\
  Z.of_nat n <= capacity c /\ bytes_at c = 8 + 8 * capacity c.
Proof.
  intros L. destruct n as [|[|[|[|[|[|[|[|[|n]]]]]]]]]; try lia. all:
  cbn [slot_class]; split;
    [ eapply enter; [exact def_classify|reflexivity|]; unfold classify_body; choose_class
    | split;
      [ eapply enter; [exact def_slots|reflexivity|]; unfold slots_body; lookup_class
      | split;
        [ eapply enter; [exact def_byte_size|reflexivity|]; unfold byte_size_body; lookup_class
        | split; [vm_compute;congruence|reflexivity]]]].
Qed.
End Storage.

Theorem reuse_capacity P n m : stack_limit P = None ->
  (1 <= n <= 8)%nat -> (1 <= m <= 8)%nat -> slot_class n = slot_class m ->
  8 + 8 * Z.of_nat m <= bytes_at (slot_class n).
Proof.
  intros S N M E. rewrite E. destruct (storage_table P S m M) as [_ [_ [_ [F B]]]]. lia.
Qed.
Print Assumptions storage_table.
Print Assumptions reuse_capacity.
