\\ Recognize a checked, ordered left fold on a contiguous byte span.
\\ The selector checks the original AST and machine instructions separately.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define sum.field
  K [object | Rest] -> (sum.field K Rest)
  K [[K V] | _] -> V
  K [_ | More] -> (sum.field K More))

(define sum.layout
  "rc" -> ["ldr w4, [x8]" "cbnz w4, 9f" "ldrh w4, [x8, #4]"
           "mov w5, #65535" "cmp w4, w5" "b.ne 9f" "ldr x4, [x8, #8]" "add x2, x8, #72"]
  "gc" -> ["ldr w4, [x8, #72]" "cmn w4, #1" "b.ne 9f" "ldr x4, [x8]" "add x2, x8, #80"])

(define sum.prefix
  Memory ->
    (append (sum.layout Memory)
      ["tbnz x10, #63, 9f" "cmp x9, x10" "b.hs 9f" "cmp x10, x4" "b.hi 9f"
       "mov x3, x9" "mov x4, x11"
       "6:" "sub x6, x10, x3" "cmp x6, #16" "b.lo 7f"
       "ldr q0, [x2, x3]" "uaddlv h1, v0.16b" "umov w5, v1.h[0]"
       "adds x4, x4, x5" "b.vs 9f" "add x3, x3, #16" "b 6b"
       "7:" "cmp x3, x10" "b.eq 8f" "ldrb w5, [x2, x3]" "adds x4, x4, x5"
       "b.vs 9f" "add x3, x3, #1" "b 7b"
       "8:" "mov x0, x4" "mov x1, #0" "ret" "9:"]))

(define sum.match
  Id Name Arg ["Tuple" "Bytes" "I64" "I64" "I64"]
    ["let" _ B ["project" _ ["var" _ Arg] "0"]
    ["let" _ I ["project" _ ["var" _ Arg] "1"]
    ["let" _ E ["project" _ ["var" _ Arg] "2"]
    ["let" _ S ["project" _ ["var" _ Arg] "3"]
    ["if" Guard ["prim" _ "eq" ["var" _ I] ["var" _ E]] ["var" _ S]
     ["call" Call Name ["tuple" _ ["var" _ B]
      ["prim" Inc "add" ["var" _ I] ["int" _ "1"]] ["var" _ E]
      ["prim" Add "add" ["var" _ S] ["prim" Read "bytes_index" ["var" _ B] ["var" _ I]]]]]]]]]]
    Memory -> [[object ["id" Id] ["sites" [Guard Call Inc Add Read]] ["prefix" (sum.prefix Memory)]]]
  _ _ _ _ _ _ -> [])

(define sum.find
  [] _ -> []
  [F | More] Memory ->
    (append (sum.match (sum.field "id" F) (sum.field "name" F) (sum.field "parameter_id" F)
                      (sum.field "argument_type" F) (sum.field "body" F) Memory)
            (sum.find More Memory)))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Plans (sum.find (sum.field "functions" A) (nth 4 Args))
  (write-to-file (nth 5 Args) (json.stringify Plans [])))
