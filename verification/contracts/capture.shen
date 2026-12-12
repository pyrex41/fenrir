\\ Read back the definitions actually installed in a fresh locked runtime.
\\ Do this before loading libraries that may affect generated binder names.
(load (nth 2 (value *argv*)))
(define cap.name
  [define F | _] -> F
  _ -> (simple-error "expected definition"))
(set cap.defs (map (/. F (ps (cap.name F))) (read-file (nth 2 (value *argv*)))))
(module.set-path [(cn (nth 3 (value *argv*)) "/")])
(module.use [json])
(define cap.term
  [] -> []
  [H | T] -> [(cap.term H) | (map (function cap.term) T)]
  X -> [object ["literal" X]] where (string? X)
  X -> [object ["integer" (str X)]] where (number? X)
  X -> (str X))

(let Stored (map (function cap.term) (value cap.defs))
     Control (tc0.i64.add-carry [9] [1] 0)
     Pos (tc0.arithmetic add ["9223372036854775807" "1"])
     Neg (tc0.arithmetic add ["-9223372036854775808" "-1"])
  (write-to-file (nth 4 (value *argv*))
    (json.stringify [object ["definitions" Stored] ["witness" (map (function str) Control)]
                          ["positive" (cap.term Pos)] ["negative" (cap.term Neg)]]
                    [[depth-limit 256] [byte-limit 1048576]])))

(let Buri (nth 5 (value *argv*))
     Code (nth 6 (value *argv*))
     Loaded (map (function load) [(cn Buri "/shen/base.shen") (cn Buri "/shen/contract-cert.shen")
                          (cn Code "/narrow-hash.shen") (cn Code "/carry-cert.shen")])
     Report (fc.report (value cap.defs))
  (write-to-file (cn (nth 4 (value *argv*)) ".carry")
                 (json.stringify Report [[depth-limit 256] [byte-limit 1048576]])))
