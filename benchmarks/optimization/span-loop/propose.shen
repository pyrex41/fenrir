\\ Propose a short-span iteration for big-endian length-prefixed keyed folds.
\\ Discover the calls and split from the program. Only the separate route
\\ verifier can license replacing a whole tail iteration.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define span.get
  K [object | Rest] -> (span.get K Rest)
  K [[K V] | _] -> V
  K [_ | Rest] -> (span.get K Rest))

(define span.name
  I [F | Fs] -> (if (= (span.get "id" F) I) (span.get "name" F) (span.name I Fs)))

(define span.has
  F ["call" _ F _] -> true
  F [X | Xs] -> (or (span.has F X) (span.has F Xs))
  _ _ -> false)

(define span.upper
  ["prim" _ "gt" ["var" _ _] ["int" _ N]] -> N
  [X | Xs] -> (let A (span.upper X) (if (= A none) (span.upper Xs) A))
  _ -> none)

(define span.width
  "1" -> 1
  "3" -> 2
  "7" -> 3
  "15" -> 4
  "31" -> 5
  "63" -> 6
  "127" -> 7
  "255" -> 8
  _ -> -1)

(define span.groups
  [_] -> 0
  [_ _] -> 1
  [_ _ _ _] -> 2
  _ -> 9)

(define span.emit
  Id Limit Shift Sum Path ->
    (let Label (cn "Lspan" Id)
         Slow (cn Label "Slow") Stop (cn Label "Stop")
         Loop (cn Label "Loop") Next (cn Label "Next")
         Header ["ldr w0, [x9]" (cn "cbnz w0, " Slow) "ldrh w0, [x9, #4]"
                 "mov w1, #65535" "cmp w0, w1" (cn "b.ne " Slow)
                 "ldr x0, [x9, #8]" "lsr x1, x0, #31" (cn "cbnz x1, " Slow)
                 "cmp x10, x0" (cn "b.hs " Slow)
                 "stp x19, x20, [sp, #-16]!" "stp x21, x22, [sp, #-16]!"
                 "stp x13, x14, [sp, #-16]!" "stp x11, x12, [sp, #-16]!"
                 "mov x19, x8" "mov x20, x9" "mov x21, x10" "mov x22, x0"]
         Read [(cn Loop ":") "sub x0, x22, x21" "cmp x0, #11" (cn "b.lo " Stop)
               "add x1, x20, x21" "ldrh w10, [x1, #72]" "rev16 w10, w10"
               "sub w10, w10, #1" "sub w2, w10, #1" "cmp w2, #7" (cn "b.hi " Stop)
               "ldrb w9, [x1, #74]" (make-string "cmp w9, #~A" Limit) (cn "b.hi " Stop)
               "add x0, x10, #3" "adds x13, x19, x0" (cn "b.vs " Stop)
               "add x12, x21, x0" "ldur x2, [x1, #75]" "neg w3, w10"
               "lsl w3, w3, #3" "lsl x2, x2, x3" "fmov d0, x2"
               "uaddlv h1, v0.8b" "umov w11, v1.h[0]"
               (make-string "lsr x0, x9, #~A" Shift) "ldr x8, [sp, x0, lsl #3]"]
         Update (subst (cn "b " Next) "ret" (span.get "code" Path))
         Exit [(cn "b " Stop) (cn Next ":") "mov x19, x13" "mov x21, x12" (cn "b " Loop)
               (cn Stop ":") "mov x8, x19" "mov x9, x20" "mov x10, x21"
               "ldp x11, x12, [sp], #16" "ldp x13, x14, [sp], #16"
               "ldp x21, x22, [sp], #16" "ldp x19, x20, [sp], #16" (cn Slow ":")]
      [[object ["id" Id] ["sum" (span.get "id" Sum)] ["path" (span.get "id" Path)]
               ["code" (append Header (append Read (append Update Exit)))]]]))

(define span.fn
  Id Self ["Tuple" "I64" "Bytes" "I64" | Groups] [] B Sum Path ->
    (let N (span.upper B)
         Shift (- (span.width N) (span.groups Groups))
      (if (and (>= Shift 0) (span.has Self B)
               (span.has (span.name (span.get "id" Sum) (value span.*fs*)) B)
               (span.has (span.name (span.get "id" Path) (value span.*fs*)) B))
          (span.emit Id N Shift Sum Path) []))
  _ _ _ _ _ _ _ -> [])

(define span.find
  [F | Fs] [Sum] [Path] ->
    (append (span.fn (span.get "id" F) (span.get "name" F) (span.get "argument_type" F)
                     (span.get "effects" F) (span.get "body" F) Sum Path)
            (span.find Fs [Sum] [Path]))
  _ _ _ -> [])

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Fs (set span.*fs* (span.get "functions" A))
     Sum (json.parse (read-file-as-string (nth 4 Args)) [])
     Path (json.parse (read-file-as-string (nth 5 Args)) [])
  (write-to-file (nth 6 Args) (json.stringify (span.find Fs Sum Path) [])))
