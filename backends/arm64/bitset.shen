\\ Propose guarded operations for a pair of I64 arguments. The checker
\\ resolves the dependency of insert on the membership predicate.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define bits.field
  K [object | Rest] -> (bits.field K Rest)
  K [[K V] | _] -> V
  K [_ | More] -> (bits.field K More))

(define bits.plan
  Id Kind Sites ->
    (let Slow (cn "LbitSlow" Id)
         Guard [(cn "tbnz x8, #63, " Slow) "cmp x9, #0" (cn "b.le " Slow)
                "sub x2, x9, #1" "tst x2, x9" (cn "b.ne " Slow)]
         Fast (if (= Kind "test") ["tst x8, x9" "cset x0, ne"] ["orr x0, x8, x9"])
      [[object ["id" Id] ["kind" Kind] ["sites" Sites]
               ["code" (append Guard (append Fast ["mov x1, #0" "ret" (cn Slow ":")]))]]]))

(define bits.pattern
  Id X Y "Bool"
    ["if" T ["prim" _ "lt" ["var" _ X] ["var" _ Y]] ["bool" _ false]
     ["let" _ Q ["prim" D "div" ["var" _ X] ["var" _ Y]]
      ["prim" E "eq" ["prim" S "sub" ["var" _ Q]
        ["prim" M "mul" ["int" _ "2"] ["prim" H "div" ["var" _ Q] ["int" _ "2"]]]]
       ["int" _ "1"]]]] -> (bits.plan Id "test" [T D E S M H])
  Id X Y "I64"
    ["if" T ["prim" _ "lt" ["var" _ X] ["var" _ Y]]
      ["prim" A "add" ["var" _ X] ["var" _ Y]]
      ["if" _ ["call" C Name ["tuple" _ ["var" _ X] ["var" _ Y]]] ["var" _ X]
              ["prim" B "add" ["var" _ X] ["var" _ Y]]]]
    -> (bits.plan Id "insert" [T A C B]) where (element? Name (value bits.*tests*))
  _ _ _ _ _ -> [])

(define bits.fn
  Id P ["Tuple" "I64" "I64"] R []
   ["let" _ X ["project" _ ["var" _ P] "0"]
    ["let" _ Y ["project" _ ["var" _ P] "1"] Body]] -> (bits.pattern Id X Y R Body)
  _ _ _ _ _ _ -> [])

(define bits.find
  [] _ -> []
  [F | Fs] Pass ->
    (let R (bits.field "result_type" F)
         Found (if (= R Pass)
                   (bits.fn (bits.field "id" F) (bits.field "parameter_id" F)
                            (bits.field "argument_type" F) R (bits.field "effects" F) (bits.field "body" F))
                   [])
         Saved (if (and (= R "Bool") (not (= Found [])))
                   (set bits.*tests* [(bits.field "name" F) | (value bits.*tests*)]) skip)
       (append Found (bits.find Fs Pass))))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Fs (bits.field "functions" A)
     Reset (set bits.*tests* [])
     Tests (bits.find Fs "Bool")
     Plans (append Tests (bits.find Fs "I64"))
  (write-to-file (nth 4 Args) (json.stringify Plans [])))
