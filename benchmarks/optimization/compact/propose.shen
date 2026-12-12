\\ Local rewrites of previously validated region fragments. Tokens only
\\ guide the search. The checker reads the original assembly independently.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define compact.next
  "8" "16" -> true
  "16" "24" -> true
  "24" "32" -> true
  "32" "40" -> true
  "40" "48" -> true
  "48" "56" -> true
  "56" "64" -> true
  _ _ -> false)

(define compact.select
  D "0" "1" -> (make-string "cset ~A, eq" D)
  D "1" "0" -> (make-string "cset ~A, ne" D)
  D A B -> (make-string "csel ~A, ~A, ~A, ne" D A B))

(define compact.run
  _ [] Out -> (reverse Out)
  I [["adrp" R L] ["add" R R "lo12" L] | Xs] Out ->
    (compact.run (+ I 2) Xs [[I "address" (make-string "adr ~A, ~A" R L)] | Out]) where (= "b" (pos L 1))
  I [["adrp" R L "PAGE"] ["add" R R L "PAGEOFF"] | Xs] Out ->
    (compact.run (+ I 2) Xs [[I "address" (make-string "adr ~A, ~A" R L)] | Out]) where (= "b" (pos L 1))
  I [["ldr" A B N] ["ldr" C B M] | Xs] Out ->
    (compact.run (+ I 2) Xs [[I "pair" (make-string "ldp ~A, ~A, [~A, #~A]" A C B N)] | Out])
    where (and (compact.next N M) (and (not (= A B)) (not (= A C))))
  I [["cbz" Test Else] ["mov" D A] ["b" Join] [Else] ["mov" D B] ["b" Join]
     [Join] | Xs] Out ->
    (compact.run (+ I 7) Xs [[I "select" (make-string "cmp ~A, #0" Test)
        (compact.select D A B) (cn Join ":")] | Out])
  I [["b" L] [L] | Xs] Out ->
    (compact.run (+ I 2) Xs [[I "fall" (cn L ":")] | Out])
  I [_ | Xs] Out -> (compact.run (+ I 1) Xs Out))

(let Args (value *argv*)
     Lines (json.parse (read-file-as-string (nth 3 Args)) [[byte-limit 16777216]])
  (write-to-file (nth 4 Args) (json.stringify (compact.run 0 Lines []) [])))
