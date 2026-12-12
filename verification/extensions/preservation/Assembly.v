From Coq Require Import String List.
Import ListNotations.
Open Scope string_scope.
Definition standalone_add : list string := ["adds x0, x1, x0"; "b.vc 1f"; "mov sp, x9"; "mov x1, #1"; "b Lreport17"; "1:"].
Definition expression_add : list string := ["adds x0, x1, x0"; "b.vc 1f"; "mov sp, x9"; "mov x1, #1"; "ret"; "1:"].
Definition managed_add : list string := ["adds x0, x1, x0"; "b.vc 1f"; "mov x1, #1"; "bl Lreport23"; "b Lunwind"; "1:"].
