(* A proof of translation for the pair schema, independent of the production
   parser. A candidate supplies binder spellings and variable uses. Reprinting
   must match every source byte. Resolve uses before comparing either tree. *)
Require Import Link CheckedAdd Driver SourceData Call Image.
Open Scope string_scope.
Open Scope N_scope.

Record clause := Clause { left_id:N; right_id:N; lhs:N; rhs:N }.

Definition header :=
  (t "(effect Inputs durable (fetch Unit --> I64))" ++ [10] ++
   t "(define main {(Tuple I64 I64) --> I64}" ++ [10])%list.
Definition spelling_of c :=
  (header ++ [32;32;left_id c;32;right_id c] ++ t " -> (+ " ++
   [lhs c;32;rhs c;41;41;10])%list.
Definition propose s := Clause (nth 86 s 0) (nth 88 s 0) (nth 96 s 0) (nth 98 s 0).
Definition lower n := ((97 <=? n) && (n <=? 122))%bool.
Definition resolve_id c n :=
  if n =? left_id c then Some (t "3")
  else if n =? right_id c then Some (t "7") else None.
Definition recognize s :=
  let c := propose s in
  if (text_eqb s (spelling_of c) && lower (left_id c) && lower (right_id c)
      && negb (left_id c =? right_id c))%bool then
    match resolve_id c (lhs c), resolve_id c (rhs c) with
    | Some l,Some r => Some (l,r)
    | _,_ => None end
  else None.

Definition str x := VStr (t x).
Definition tag x := VSym (t x).
(* Both projections are evaluated in order. The harness converts the
   artifact tags to symbols and projection indices to exact integers. *)
Definition body_of (label:string -> value) p q l r :=
  let var n v := values [label "var";str n;VStr v] in
  values [label "let";str "2";str "3";
    values [label "project";str "4";var "5" (t "1");p];
    values [label "let";str "6";str "7";
      values [label "project";str "8";var "9" (t "1");q];
      values [label "prim";str "10";label "add";var "11" l;var "12" r]]].

Definition state_for l r a b :=
  let body := body_of tag (int 0) (int 1) l r in
  let row := values [str "1";body] in
  let input := values [tag "tuple";values [tag "int";VStr a];values [tag "int";VStr b]] in
  let env := values [values [str "1";input]] in
  let codes := values [values [str "0";row]] in
  let names := values [values [tag "fn-main";str "0"]] in
  let ops := values [values [str "Inputs";str "fetch";str "I64"]] in
  let ctx := values [tag "dm-context";values [str "Inputs"];ops;VNil] in
  values [tag "dm-state";
    values [tag "tc1-state";values [tag "evaluate";body;VBool true];env;VNil;codes;names];
    int 0;ctx].

Theorem exact_source :
  recognize source_bytes = Some (t "3",t "7") /\
  signature = values [str "main";str "0";str "1";
    values [str "Tuple";str "I64";str "I64"];str "I64";VNil] /\
  expression = body_of str (str "0") (str "1") (t "3") (t "7") /\
  position = values [str "verification/add-image/pair.fen";str "3";str "10";str "10"] /\
  (* The site starts at the opening parenthesis, immediately before +. *)
  firstn 2 (skipn (List.length header + 9) source_bytes) = [40;43] /\
  site_bytes = octets "trap at: verification/add-image/pair.fen:3:10"%string /\
  forall a b, initial a b = state_for (t "3") (t "7") a b.
Proof. repeat split;reflexivity. Qed.

Theorem translated a b :
  match recognize source_bytes with
  | Some (l,r) => expression = body_of str (str "0") (str "1") l r /\
                 initial a b = state_for l r a b
  | None => False end.
Proof. destruct exact_source as (R & _ & E & _ & _ & _ & S). rewrite R. auto. Qed.
Print Assumptions exact_source.
Print Assumptions translated.
