(* Relate the linked-code exit slice to the actual wrapper return.
   The log level remains an external premise until startup is proved. *)
Require Import Link Exit.
Open Scope Z_scope.
Definition observe_exit s :=
  option_map (fun t => (ip t,r8 t,r0 t,depth t,
    List.forallb (fun '(a,n,_) => area a n) (spills t))) (exit_run 48 0 s).

Lemma quiet_scratch status g h y r f :
  status = 0 \/ status = 1 ->
  observe_exit (Spt 0x1000f0 0 status g h y r f nil) =
    Some (0x1029c4,94,status,-48,true).
Proof. intros [->| ->];vm_compute;reflexivity. Qed.
Print Assumptions quiet_scratch.
