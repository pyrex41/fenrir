Require Import Machine.
Definition reverse_name := (t "reverse").
Definition reverse_params : list name := [(t "V4053")].
Definition reverse_body := (ECall (t "shen.reverse-help") [(EVar (t "V4053")); ENil]).
Definition rev_aux_name := (t "shen.reverse-help").
Definition rev_aux_params : list name := [(t "V4058"); (t "V4059")].
Definition rev_aux_body := (ECond [((ECall (t "=") [ENil; (EVar (t "V4058"))]), (EVar (t "V4059"))); ((ECall (t "cons?") [(EVar (t "V4058"))]), (ECall (t "shen.reverse-help") [(ECall (t "tl") [(EVar (t "V4058"))]); (ECall (t "cons") [(ECall (t "hd") [(EVar (t "V4058"))]); (EVar (t "V4059"))])])); ((EBool true), (ECall (t "simple-error") [(EStr [97%N; 116%N; 116%N; 101%N; 109%N; 112%N; 116%N; 32%N; 116%N; 111%N; 32%N; 114%N; 101%N; 118%N; 101%N; 114%N; 115%N; 101%N; 32%N; 97%N; 32%N; 110%N; 111%N; 110%N; 45%N; 108%N; 105%N; 115%N; 116%N; 10%N])]))]).
Definition size_name := (t "length").
Definition size_params : list name := [(t "V4092")].
Definition size_body := (ECall (t "shen.length-h") [(EVar (t "V4092")); (ENum (NInt (0)%Z))]).
Definition size_aux_name := (t "shen.length-h").
Definition size_aux_params : list name := [(t "V4097"); (t "V4098")].
Definition size_aux_body := (ECond [((ECall (t "=") [ENil; (EVar (t "V4097"))]), (EVar (t "V4098"))); ((EBool true), (ECall (t "shen.length-h") [(ECall (t "tl") [(EVar (t "V4097"))]); (ECall (t "+") [(EVar (t "V4098")); (ENum (NInt (1)%Z))])]))]).
Definition msd_name := (t "tc0.i64.cmp-msd").
Definition msd_params : list name := [(t "V1308"); (t "V1309")].
Definition msd_body := (ECond [((EAnd (ECall (t "=") [ENil; (EVar (t "V1308"))]) (ECall (t "=") [ENil; (EVar (t "V1309"))])), (ENum (NInt (0)%Z))); ((EAnd (ECall (t "cons?") [(EVar (t "V1308"))]) (EAnd (ECall (t "cons?") [(EVar (t "V1309"))]) (ECall (t "<") [(ECall (t "hd") [(EVar (t "V1308"))]); (ECall (t "hd") [(EVar (t "V1309"))])]))), (ENum (NInt (-1)%Z))); ((EAnd (ECall (t "cons?") [(EVar (t "V1308"))]) (EAnd (ECall (t "cons?") [(EVar (t "V1309"))]) (ECall (t ">") [(ECall (t "hd") [(EVar (t "V1308"))]); (ECall (t "hd") [(EVar (t "V1309"))])]))), (ENum (NInt (1)%Z))); ((EAnd (ECall (t "cons?") [(EVar (t "V1308"))]) (ECall (t "cons?") [(EVar (t "V1309"))])), (ECall (t "tc0.i64.cmp-msd") [(ECall (t "tl") [(EVar (t "V1308"))]); (ECall (t "tl") [(EVar (t "V1309"))])])); ((EBool true), (ECall (t "shen.f-error") [(ESym (t "tc0.i64.cmp-msd"))]))]).
Definition by_size_name := (t "tc0.i64.cmp-length").
Definition by_size_params : list name := [(t "V1322"); (t "V1323"); (t "V1324"); (t "V1325")].
Definition by_size_body := (ECond [((ECall (t "<") [(EVar (t "V1322")); (EVar (t "V1323"))]), (ENum (NInt (-1)%Z))); ((ECall (t ">") [(EVar (t "V1322")); (EVar (t "V1323"))]), (ENum (NInt (1)%Z))); ((EBool true), (ECall (t "tc0.i64.cmp-msd") [(ECall (t "reverse") [(EVar (t "V1324"))]); (ECall (t "reverse") [(EVar (t "V1325"))])]))]).
Definition cmp_name := (t "tc0.i64.cmp").
Definition cmp_params : list name := [(t "V1326"); (t "V1327")].
Definition cmp_body := (ECall (t "tc0.i64.cmp-length") [(ECall (t "length") [(EVar (t "V1326"))]); (ECall (t "length") [(EVar (t "V1327"))]); (EVar (t "V1326")); (EVar (t "V1327"))]).
