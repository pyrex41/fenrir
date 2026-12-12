\\ Pure RC record increments. No stores until all selected additions fit.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define inc.get
  K [object | Rest] -> (inc.get K Rest)
  K [[K V] | _] -> V
  K [_ | Rest] -> (inc.get K Rest))

(define inc.variants
  [] _ -> []
  [D | Ds] I ->
    (let Cs (inc.get "constructors" D)
      (append (inc.tags Cs I) (inc.variants Ds (+ I (length Cs))))))

(define inc.tags
  [] _ -> []
  [C | Cs] I -> [[(inc.get "name" C) I (inc.get "fields" C)] | (inc.tags Cs (+ I 1))])

(define inc.param
  _ [] -> fail
  V [[V X] | _] -> X
  V [_ | Ps] -> (inc.param V Ps))

(define inc.delta
  ["var" _ V] Ps -> (inc.param V Ps)
  ["int" _ N] _ -> (cn "#" N) where (element? N ["1" "2" "3" "4" "5" "6" "7" "8"])
  _ _ -> fail)

(define inc.ready
  fail _ _ _ _ _ _ _ -> fail
  Operand Id Vs Es Ps I T Rest ->
    (let Addr (make-string "[x8, #~A]" (* 8 I))
         D (make-string "x~A" T)
         Next (inc.actions Vs Es Ps (+ I 1) (+ T 1) Rest)
      (inc.push Next Id [(make-string "ldr ~A, ~A" D Addr)
                         (make-string "adds ~A, ~A, ~A" D D Operand)
                         "b.vs 9f"] (make-string "str ~A, ~A" D Addr))))

(define inc.push
  fail _ _ _ -> fail
  [Ids Ops Stores] Id Prefix Store -> [[Id | Ids] (append Prefix Ops) [Store | Stores]])

(define inc.actions
  [] [] Ps I T Rest -> [[] [] Rest]
  [V | Vs] [["var" _ V] | Es] Ps I T Rest -> (inc.actions Vs Es Ps (+ I 1) T Rest)
  [V | Vs] [["prim" Id "add" ["var" _ V] D] | Es] Ps I T Rest ->
    (inc.ready (inc.delta D Ps) Id Vs Es Ps I T Rest)
  _ _ _ _ _ _ -> fail)

(define inc.body
  C Vs ["construct" _ _ C | Es] Ps ->
    (inc.actions Vs Es Ps 1 0 ["mov x0, x8" "mov x1, #0" "ret"])
  _ _ _ _ -> fail)

(define inc.fork
  [Is X Y] [Js A B] R -> [(append Is Js) [(cn (cn "tbnz " R) ", #0, 8f") |
    (append X (append Y ["8:" | (append A B)]))]] where (not (= R fail))
  _ _ _ -> fail)

(define inc.paths
  C Vs Body Ps none ->
    (let S (inc.body C Vs Body Ps)
      (if (= S fail) fail [(hd S) (append (nth 2 S) (nth 3 S))]))
  C Vs ["if" _ ["prim" _ "eq" ["var" _ Key] ["var" _ Even]] A B] Ps [Key Even] ->
    (inc.fork (inc.body C Vs A Ps) (inc.body C Vs B Ps) (inc.param Key Ps))
  _ _ _ _ _ -> fail)

(define inc.scalar?
  [] -> true
  ["I64" | Ts] -> (inc.scalar? Ts)
  _ -> false)

(define inc.plan
  _ _ _ fail -> []
  _ _ _ [[] _] -> []
  Id C [[C N Ts] | _] [Sites Code] ->
    (if (inc.scalar? Ts)
        [[object ["id" Id] ["variant" C] ["sites" Sites]
                 ["code" (append ["ldr w0, [x8]" "cmp w0, #1" "b.ne 9f"
                                  "ldrh w0, [x8, #4]" (make-string "cmp w0, #~A" N) "b.ne 9f"]
                                 (append Code ["9:"]))]]]
        [])
  Id C [_ | More] X -> (inc.plan Id C More X))

(define inc.arms
  _ [] _ _ -> []
  Id [[C Vs B] | Arms] Ps Test ->
    (append (inc.plan Id C (value inc.*tags*) (inc.paths C Vs B Ps Test))
            (inc.arms Id Arms Ps Test)))

(define inc.match
  Id V ["match" _ ["var" _ V] | Arms] Ps Test -> (inc.arms Id Arms Ps Test)
  _ _ _ _ _ -> [])

(define inc.unpack
  Id P V [] ["let" _ Even ["prim" _ "mul" ["int" _ "2"]
       ["prim" _ "div" ["var" _ Key] ["int" _ "2"]]] B] I Ps ->
    (inc.match Id V B Ps [Key Even])
  Id P V [] Body I Ps -> (inc.match Id V Body Ps none)
  Id P V ["I64" | Ts] ["let" _ X ["project" _ ["var" _ P] J] B] I Ps ->
    (inc.unpack Id P V Ts B (+ I 1) [[X (make-string "x~A" (+ 8 I))] | Ps])
      where (and (< I 8) (= J (str I)))
  _ _ _ _ _ _ _ -> [])

(define inc.fn
  Id P ["Tuple" ["Data" T] | Ts] ["Data" T] []
    ["let" _ V ["project" _ ["var" _ P] "0"] B] -> (inc.unpack Id P V Ts B 1 [])
  _ _ _ _ _ _ -> [])

(define inc.all
  [] -> []
  [F | Fs] -> (append (inc.fn (inc.get "id" F) (inc.get "parameter_id" F)
                               (inc.get "argument_type" F) (inc.get "result_type" F)
                               (inc.get "effects" F) (inc.get "body" F))
                       (inc.all Fs)))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Ts (set inc.*tags* (inc.variants (inc.get "datatypes" A) 7))
     Plans (inc.all (inc.get "functions" A))
  (write-to-file (nth 4 Args) (json.stringify Plans [])))
