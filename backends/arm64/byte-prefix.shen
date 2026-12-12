\\ Recognize pure range predicates, guarded translations, and optional
\\ case-folded comparison of byte slices. Call dependencies are checked
\\ again at selection, so neither function names nor declaration order matter.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define bp.field
  K [object | Rest] -> (bp.field K Rest)
  K [[K V] | _] -> V
  K [_ | Rest] -> (bp.field K Rest))

(define bp.scan
  Id ->
    (let S (cn "LprefixSlow" Id) Y (cn "LprefixYes" Id)
         N (cn "LprefixNo" Id) L (cn "LprefixLoop" Id) C (cn "LprefixCompare" Id)
      ["ldr w0, [x8]" "ldr w1, [x10]" "orr w0, w0, w1" (cn "cbnz w0, " S)
       "ldrh w0, [x8, #4]" "ldrh w1, [x10, #4]" "and w0, w0, w1"
       "mov w2, #65535" "cmp w0, w2" (cn "b.ne " S)
       "ldr x4, [x10, #8]" "ldr x5, [x8, #8]" "orr x0, x4, x5" (cn "tbnz x0, #63, " S)
       "subs x4, x4, x11" (cn "b.lo " S) (cn "b.eq " Y)
       "subs x5, x5, x9" (cn "b.lo " S) "cmp x5, x4" (cn "b.lo " N)
       "add x2, x8, x9" "add x2, x2, #72" "add x3, x10, x11" "add x3, x3, #72"
       (cn L ":") "ldrb w0, [x2], #1" "ldrb w1, [x3], #1" (cn "cbz x12, " C)
       "sub w5, w0, #65" "cmp w5, #25" "add w5, w0, #32" "csel w0, w5, w0, ls"
       (cn C ":") "cmp w0, w1" (cn "b.ne " N) "subs x4, x4, #1" (cn "b.ne " L)
       (cn Y ":") "mov x0, #1" "mov x1, #0" "ret"
       (cn N ":") "mov x0, #0" "mov x1, #0" "ret" (cn S ":")]))

(define bp.plan
  Id Kind Helper Code ->
    [[object ["id" Id] ["kind" Kind] ["helper" Helper] ["code" Code]]])

(define bp.match
  Id _ [A L H]
    ["if" _ ["prim" _ "lt" ["var" _ A] ["var" _ L]] ["bool" _ false]
       ["prim" _ "le" ["var" _ A] ["var" _ H]]] ->
    (bp.plan Id "range" "" ["cmp x8, x9" "ccmp x8, x10, #0, ge" "cset x0, le" "mov x1, #0" "ret"])
  Id _ [X]
    ["if" _ ["call" _ F ["tuple" _ ["var" _ X] ["int" _ "65"] ["int" _ "90"]]]
      ["prim" _ "add" ["var" _ X] ["int" _ "32"]] ["var" _ X]] ->
    (bp.plan Id "lower" F ["sub x1, x0, #65" "cmp x1, #25" "add x2, x0, #32"
                           "csel x0, x2, x0, ls" "mov x1, #0" "ret"])
  Id Self [A I B J Fold]
    ["if" _ ["prim" _ "eq" ["var" _ J] ["prim" _ "bytes_length" ["var" _ B]]] ["bool" _ true]
      ["if" _ ["prim" _ "ge" ["var" _ I] ["prim" _ "bytes_length" ["var" _ A]]] ["bool" _ false]
        ["let" _ X ["prim" _ "bytes_index" ["var" _ A] ["var" _ I]]
          ["if" _ ["prim" _ "eq"
            ["if" _ ["var" _ Fold] ["call" _ F ["var" _ X]] ["var" _ X]]
            ["prim" _ "bytes_index" ["var" _ B] ["var" _ J]]]
          ["call" _ Self ["tuple" _ ["var" _ A] ["prim" _ "add" ["var" _ I] ["int" _ "1"]]
            ["var" _ B] ["prim" _ "add" ["var" _ J] ["int" _ "1"]] ["var" _ Fold]]]
          ["bool" _ false]]]]] -> (bp.plan Id "prefix" F (bp.scan Id))
  _ _ _ _ -> [])

(define bp.unpack
  Id Self P Vs ["let" _ V ["project" _ ["var" _ P] I] B] ->
    (bp.unpack Id Self P (append Vs [V]) B) where (= I (str (length Vs)))
  Id Self P [] Body -> (bp.match Id Self [P] Body)
  Id Self _ Vs Body -> (bp.match Id Self Vs Body))

(define bp.all
  [] -> []
  [F | Fs] ->
    (let Plan (if (= [] (bp.field "effects" F))
                  (bp.unpack (bp.field "id" F) (bp.field "name" F)
                             (bp.field "parameter_id" F) [] (bp.field "body" F)) [])
      (append Plan (bp.all Fs))))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
  (write-to-file (nth 4 Args) (json.stringify (bp.all (bp.field "functions" A)) [])))
