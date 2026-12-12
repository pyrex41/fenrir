\\ Resolve lexical variables in the installed KLambda body. Keep a literal
\\ ECond/EAnd tree as well as the distinct proposal for the rule checker.
(define fc.expr
  [] _ -> [nil]
  [cond | Pairs] Env ->
    [cond (map (/. Pair [(fc.expr (hd Pair) Env) (fc.expr (nth 2 Pair) Env)]) Pairs)]
  [and A B] Env -> [and (fc.expr A Env) (fc.expr B Env)]
  [let V A B] Env -> [let (str V) (fc.expr A Env) (fc.expr B [V | Env])]
  [if C Y N] Env -> [if (fc.expr C Env) (fc.expr Y Env) (fc.expr N Env)]
  [F | As] Env -> [call (str F) (map (/. A (fc.expr A Env)) As)]
  true _ -> [bool true]
  false _ -> [bool false]
  N _ -> [num N] where (number? N)
  V Env -> [var (str V)] where (element? V Env)
  Sym _ -> [sym (str Sym)])

(define fc.ifs
  [[[bool true] Body]] -> (fc.lower Body)
  [[C Body] | More] -> [if (fc.lower C) (fc.lower Body) (fc.ifs More)])

(define fc.lower
  [cond Pairs] -> (fc.ifs Pairs)
  [and C B] -> [if (fc.lower C) (fc.lower B) [bool false]]
  [let X A B] -> [let X (fc.lower A) (fc.lower B)]
  [if C A B] -> [if (fc.lower C) (fc.lower A) (fc.lower B)]
  [call F Args] -> [call F (map (function fc.lower) Args)]
  X -> X)

(define fc.ctx
  "tc0.i64.add-carry" -> [[rec "tc0.i64.add-carry"] [side "strict decrease"]]
  "shen.f-error" -> [[hyp "shen.f-error"] [side "unreachable for proper digits"]]
  F -> [[prim F]])

(define fc.derive
  [if C Y N] -> [rule r_if [(fc.derive C) (fc.derive Y) (fc.derive N)]]
  [let X A B] -> [rule r_let [(fc.derive A) (fc.derive B)]]
  [call F Args] -> [rule r_call [[rule aj_ctx (fc.ctx F)] | (map (function fc.derive) Args)]]
  [Tag | _] -> [rule r_val []] where (element? Tag [var num bool nil sym]))

(define fc.program
  Name Params Body -> [program [[Name Params Body]]
    [call Name [[call "cons" [[num 9] [nil]]] [call "cons" [[num 1] [nil]]] [num 0]]]])

(define fc.cert
  [program [[F Ps B]] M] FP Measures ->
    [contract-certificate (buri.cc-format) (buri.cc-theory) [program "carry" FP] (buri.cc-evaluator)
     [statement "digit carry" total] [hypotheses ["shen.f-error"]] [measures Measures]
     [bodies [[F (fc.derive B)]]] [main (fc.derive M)]])

(define fc.wire
  [] -> []
  [H | T] -> [(fc.wire H) | (map (function fc.wire) T)]
  X -> X where (string? X)
  X -> (str X))

(define fc.report
  [[defun tc0.i64.add-carry Xs Body] | _] ->
    (let F "tc0.i64.add-carry" Ps (map (function str) Xs)
         E (fc.expr Body Xs)
         Raw (fc.program F Ps E)
         P (fc.program F Ps (fc.lower E))
         Ms [[F "twice max length plus one empty"]]
         FP (buri.cc-fingerprint P)
         Cert (fc.cert P FP Ms)
         RawCert (fc.cert P (buri.cc-fingerprint Raw) Ms)
      (fc.wire [[raw Raw] [proposed P] [certificate Cert]
                [raw-result (buri.contract-check Raw RawCert)]
                [result (buri.contract-check P Cert)]
                [no-measure (buri.contract-check P (fc.cert P FP []))]
                [stale (buri.contract-check Raw Cert)]]))
  [_ | More] -> (fc.report More))
