(* Generated candidate only. Checked in SpaceSlice. *)
From Coq Require Import ZArith.
Open Scope Z_scope.
Definition space_cover (x:Z) : Prop := (9 <= x <= 13) \/ x = 32.
Print Assumptions space_cover.
