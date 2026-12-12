Require Import Machine.
Definition empty_p_name := (t "empty?").
Definition empty_p_params : list name := [(t "V3975")].
Definition empty_p_body := (ECond [((ECall (t "=") [ENil; (EVar (t "V3975"))]), (EBool true)); ((EBool true), (EBool false))]).
Definition fail_name := (t "fail").
Definition fail_params : list name := [].
Definition fail_body := (ESym (t "shen.fail!")).
Definition list_p_name := (t "shen.list?").
Definition list_p_params : list name := [(t "V7117")].
Definition list_p_body := (EOr (ECall (t "empty?") [(EVar (t "V7117"))]) (ECall (t "cons?") [(EVar (t "V7117"))])).
Definition arg_str_name := (t "shen.arg->str").
Definition arg_str_params : list name := [(t "V7072"); (t "V7073")].
Definition arg_str_body := (ECond [((ECall (t "=") [(EVar (t "V7072")); (ECall (t "fail") [])]), (EStr [46%N; 46%N; 46%N])); ((ECall (t "shen.list?") [(EVar (t "V7072"))]), (ECall (t "shen.list->str") [(EVar (t "V7072")); (EVar (t "V7073"))])); ((ECall (t "string?") [(EVar (t "V7072"))]), (ECall (t "shen.str->str") [(EVar (t "V7072")); (EVar (t "V7073"))])); ((ECall (t "absvector?") [(EVar (t "V7072"))]), (ECall (t "shen.vector->str") [(EVar (t "V7072")); (EVar (t "V7073"))])); ((EBool true), (ECall (t "shen.atom->str") [(EVar (t "V7072"))]))]).
Definition str_str_name := (t "shen.str->str").
Definition str_str_params : list name := [(t "V7091"); (t "V7092")].
Definition str_str_body := (ECond [((ECall (t "=") [(ESym (t "shen.a")); (EVar (t "V7092"))]), (EVar (t "V7091"))); ((EBool true), (ECall (t "@s") [(ECall (t "n->string") [(ENum (NInt (34)%Z))]); (ECall (t "@s") [(EVar (t "V7091")); (ECall (t "n->string") [(ENum (NInt (34)%Z))])])]))]).
Definition app_str_name := (t "shen.app").
Definition app_str_params : list name := [(t "V7066"); (t "V7067"); (t "V7068")].
Definition app_str_body := (ECall (t "cn") [(ECall (t "shen.arg->str") [(EVar (t "V7066")); (EVar (t "V7068"))]); (EVar (t "V7067"))]).
Definition nonempty_name := (t "shen.+string?").
Definition nonempty_params : list name := [(t "V868")].
Definition nonempty_body := (ECond [((ECall (t "=") [(EStr []); (EVar (t "V868"))]), (EBool false)); ((EBool true), (ECall (t "string?") [(EVar (t "V868"))]))]).
Definition first_char_name := (t "hdstr").
Definition first_char_params : list name := [(t "V4044")].
Definition first_char_body := (ECall (t "pos") [(EVar (t "V4044")); (ENum (NInt (0)%Z))]).
Definition explode_name := (t "explode").
Definition explode_params : list name := [(t "V4079")].
Definition explode_body := (ECall (t "shen.explode-h") [(ECall (t "shen.app") [(EVar (t "V4079")); (EStr []); (ESym (t "shen.a"))])]).
Definition explode_aux_name := (t "shen.explode-h").
Definition explode_aux_params : list name := [(t "V4082")].
Definition explode_aux_body := (ECond [((ECall (t "=") [(EStr []); (EVar (t "V4082"))]), ENil); ((ECall (t "shen.+string?") [(EVar (t "V4082"))]), (ECall (t "cons") [(ECall (t "hdstr") [(EVar (t "V4082"))]); (ECall (t "shen.explode-h") [(ECall (t "tlstr") [(EVar (t "V4082"))])])])); ((EBool true), (ECall (t "simple-error") [(EStr [105%N; 109%N; 112%N; 108%N; 101%N; 109%N; 101%N; 110%N; 116%N; 97%N; 116%N; 105%N; 111%N; 110%N; 32%N; 101%N; 114%N; 114%N; 111%N; 114%N; 32%N; 105%N; 110%N; 32%N; 101%N; 120%N; 112%N; 108%N; 111%N; 100%N; 101%N; 45%N; 104%N])]))]).
Definition map_list_name := (t "map").
Definition map_list_params : list name := [(t "V4087"); (t "V4088")].
Definition map_list_body := (ECall (t "shen.map-h") [(EVar (t "V4087")); (EVar (t "V4088")); ENil]).
Definition map_aux_name := (t "shen.map-h").
Definition map_aux_params : list name := [(t "V4089"); (t "V4090"); (t "V4091")].
Definition map_aux_body := (ECond [((ECall (t "=") [ENil; (EVar (t "V4090"))]), (ECall (t "reverse") [(EVar (t "V4091"))])); ((ECall (t "cons?") [(EVar (t "V4090"))]), (ECall (t "shen.map-h") [(EVar (t "V4089")); (ECall (t "tl") [(EVar (t "V4090"))]); (ECall (t "cons") [(EApp (EVar (t "V4089")) [(ECall (t "hd") [(EVar (t "V4090"))])]); (EVar (t "V4091"))])])); ((EBool true), (ECall (t "shen.f-error") [(ESym (t "shen.map-h"))]))]).
