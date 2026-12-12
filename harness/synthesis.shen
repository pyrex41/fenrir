\\ A substitution is a list of [hole-name closed-term] pairs. Types and
\\ domain completeness are independently checked outside this producer.
(defprolog sy.pick
  [V | _] V <--;
  [_ | More] V <-- (sy.pick More V);)

(defprolog sy.fill
  [] [] <--;
  [[Name _ Domain] | Rest] [[Name V] | More] <--
    (sy.pick Domain V)
    (sy.fill Rest More);)

\\ Invert an observable goal into necessary subgoals. The only way to
\\ get a non-End result in this grammar is a successful distinct receive.
(defprolog sy.need
  ["share" _ X _ _ _ _ _ _] Goal ["receives" "2"] <--
    (when (= Goal (make-string "(tuple ~A ~A)" X X)));
  ["scope" _ _ _] "receive_removed_before_abandon" ["abandon" "receive"] <--;)

(define sy.need-for
  P Target -> (prolog? (sy.need (receive P) (receive Target) Proof) (return Proof)))

(define sy.reject
  "enumerate" _ _ -> []
  "inverse" ["share" _ _ _ _ _ C N "closed"] _ ->
    ["full-before-spawn" N C] where (> (tc0.i64.small N) (tc0.i64.small C))
  _ ["share" _ _ _ _ _ _ N _] ["receives" K] ->
    ["insufficient-sends" N K] where (< (tc0.i64.small N) (tc0.i64.small K))
  _ ["scope" W _ F] ["abandon" "receive"] ->
    ["no-waiter-removal" W F] where (or (not (= W "receive")) (not (= F "discontinue")))
  _ _ _ -> [])

(define sy.cost
  Env Keys -> (map (/. K (tc0.i64.small (fh.assoc K Env))) Keys))

(define sy.less
  [] [] -> false
  [X | Xs] [X | Ys] -> (sy.less Xs Ys)
  [X | _] [Y | _] -> (< X Y))

(define sy.insert
  X [] -> [X]
  [K | V] [[K2 | V2] | More] -> [[K | V] [K2 | V2] | More] where (sy.less K K2)
  X [Y | More] -> [Y | (sy.insert X More)])

\\ Force backtracking after collecting each answer. Sort by primary cost,
\\ then use actual core node counts once elaboration has succeeded.
(define sy.collect
  [Program Mode Target Keys] Env ->
    (let Term (sk.term Program Env)
         Proof (sy.reject Mode Term (sy.need-for Term Target))
         Save (set sy.*rows* (sy.insert [(sy.cost Env Keys) Env Proof] (value sy.*rows*)))
      false))

(define sy.generate
  Holes Query ->
    (let Reset (set sy.*rows* [])
         Exhaust (prolog? (sy.fill (receive Holes) Env)
                          (when (sy.collect (receive Query) Env)))
      (map (function tl) (value sy.*rows*))))

(define sy.best
  [] Best -> Best
  [[Cost Env] | Rest] [] -> (sy.best Rest [Cost Env])
  [[Cost Env] | Rest] [Prev Old] -> (sy.best Rest [Cost Env])
    where (sy.less (map (function tc0.i64.small) Cost) (map (function tc0.i64.small) Prev))
  [_ | Rest] Best -> (sy.best Rest Best))

\\ Refine the remaining expression grammar with counterexamples from the
\\ machine. Preserve checked intermediate traps at each operation.
(define sy.op
  "+" -> add
  "-" -> sub
  "*" -> mul
  "/" -> div)

(define sy.calc
  _ [trap T] _ -> [trap T]
  _ _ [trap T] -> [trap T]
  Op [ok L] [ok R] -> (tc0.arithmetic (sy.op Op) [L R]))

\\ Only ground, pure I64 subtrees are eligible. Substitution eliminates
\\ hole names before lookup. The sole remaining binder is the argument.
\\ Keep full trap outcomes and ordered operands, including both signs.
(define sy.eval
  Expr I ->
    (let Key [i64 [checked-arithmetic] [[input I]] Expr]
         D (value sy.*memo*)
         Hit (trap-error (shen.<-dict D Key) (/. E absent))
      (if (= Hit absent)
          (let Result (sy.compute Expr I)
            (do (shen.dict-> D Key Result) Result))
          Hit)))

(define sy.compute
  "input" I -> [ok I]
  [Op L R] I -> (sy.calc Op (sy.eval L I) (sy.eval R I))
  V _ -> [ok V])

(define sy.observed
  [ok N] -> [N]
  [trap _] -> [])

(define sy.refine
  _ [] -> []
  Expr [[I Lines] | Rest] ->
    (let Got (sy.observed (sy.eval Expr I))
      (if (= Got Lines) (sy.refine Expr Rest) ["learned-input" I Got])))

(define sy.run
  "refine" [[ "return" Expr] Envs Cases] ->
    (do (set sy.*memo* (shen.dict 4096))
        (map (/. Env (sy.refine (sk.term Expr Env) Cases)) Envs))
  "propose" [Holes Query] -> (sy.generate Holes Query)
  "minimum" Rows -> (sy.best Rows []))
