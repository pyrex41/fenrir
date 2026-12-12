Require Export Machine CompareTerms Lists.
Definition counts_name := (t "tc.same-lengths?").
Definition counts_params : list name := [(t "V2378")].
Definition counts_body := (ECond [((EAnd (ECall (t "cons?") [(EVar (t "V2378"))]) (ECall (t "cons?") [(ECall (t "tl") [(EVar (t "V2378"))])])), (EAnd (ECall (t "=") [(ECall (t "length") [(ECall (t "hd") [(EVar (t "V2378"))])]); (ECall (t "length") [(ECall (t "hd") [(ECall (t "tl") [(EVar (t "V2378"))])])])]) (ECall (t "tc.same-lengths?") [(ECall (t "tl") [(EVar (t "V2378"))])]))); ((EAnd (ECall (t "cons?") [(EVar (t "V2378"))]) (ECall (t "=") [ENil; (ECall (t "tl") [(EVar (t "V2378"))])])), (EBool true)); ((ECall (t "=") [ENil; (EVar (t "V2378"))]), (EBool true)); ((EBool true), (ECall (t "tc.malformed") []))]).
Definition classify_name := (t "pc.size-class").
Definition classify_params : list name := [(t "V3416")].
Definition classify_body := (EIf (ECall (t "<=") [(EVar (t "V3416")); (ENum (NInt (2)%Z))]) (ENum (NInt (0)%Z)) (EIf (ECall (t "<=") [(EVar (t "V3416")); (ENum (NInt (4)%Z))]) (ENum (NInt (1)%Z)) (EIf (ECall (t "=") [(EVar (t "V3416")); (ENum (NInt (5)%Z))]) (ENum (NInt (2)%Z)) (ENum (NInt (3)%Z))))).
Definition byte_size_name := (t "pc.size-class-bytes").
Definition byte_size_params : list name := [(t "V3417")].
Definition byte_size_body := (ECond [((ECall (t "=") [(ENum (NInt (0)%Z)); (EVar (t "V3417"))]), (ENum (NInt (24)%Z))); ((ECall (t "=") [(ENum (NInt (1)%Z)); (EVar (t "V3417"))]), (ENum (NInt (40)%Z))); ((ECall (t "=") [(ENum (NInt (2)%Z)); (EVar (t "V3417"))]), (ENum (NInt (48)%Z))); ((ECall (t "=") [(ENum (NInt (3)%Z)); (EVar (t "V3417"))]), (ENum (NInt (72)%Z))); ((EBool true), (ECall (t "shen.f-error") [(ESym (t "pc.size-class-bytes"))]))]).
Definition slots_name := (t "pc.size-class-fields").
Definition slots_params : list name := [(t "V3418")].
Definition slots_body := (ECond [((ECall (t "=") [(ENum (NInt (0)%Z)); (EVar (t "V3418"))]), (ENum (NInt (2)%Z))); ((ECall (t "=") [(ENum (NInt (1)%Z)); (EVar (t "V3418"))]), (ENum (NInt (4)%Z))); ((ECall (t "=") [(ENum (NInt (2)%Z)); (EVar (t "V3418"))]), (ENum (NInt (5)%Z))); ((ECall (t "=") [(ENum (NInt (3)%Z)); (EVar (t "V3418"))]), (ENum (NInt (8)%Z))); ((EBool true), (ECall (t "shen.f-error") [(ESym (t "pc.size-class-fields"))]))]).
Definition side_store := Store [] [] (
 (counts_name,FUser counts_params counts_body) ::
 (classify_name,FUser classify_params classify_body) ::
 (byte_size_name,FUser byte_size_params byte_size_body) ::
 (slots_name,FUser slots_params slots_body) ::
 (size_name,FUser size_params size_body) ::
 (size_aux_name,FUser size_aux_params size_aux_body) ::
 map (fun p => (t (prim_name p), FPrim p)) all_prims).
Lemma builtins p : installed side_store p. Proof. destruct p; reflexivity. Qed.
Lemma def_counts : user side_store counts_name counts_params counts_body.
Proof. reflexivity. Qed.
Lemma def_classify : user side_store classify_name classify_params classify_body.
Proof. reflexivity. Qed.
Lemma def_byte_size : user side_store byte_size_name byte_size_params byte_size_body.
Proof. reflexivity. Qed.
Lemma def_slots : user side_store slots_name slots_params slots_body.
Proof. reflexivity. Qed.
Lemma def_size : user side_store size_name size_params size_body.
Proof. reflexivity. Qed.
Lemma def_size_aux : user side_store size_aux_name size_aux_params size_aux_body.
Proof. reflexivity. Qed.
Global Opaque side_store.
Definition abi_bytes : list Z := [24%Z;40%Z;48%Z;72%Z].
Definition abi_fields : list Z := [2%Z;4%Z;5%Z;8%Z].
