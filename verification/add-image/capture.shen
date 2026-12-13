(load (nth 2 (value *argv*)))
(define cap.name
  [define F | _] -> F
  _ -> (simple-error "expected definition"))
(load "models/tc1/handler-machine.shen")
(load "models/tc1/durable-machine.shen")
(let Driver [dm.run dm.run-from dm.step dm.phase dm.control dm.site
             tc1.step tc1.dispatch tc1.transition tc1.lookup tc1.collect tc1.pure
             tc1.numbers tc1.pure-return tc1.site]
     Arithmetic (map (function cap.name) (read-file (nth 2 (value *argv*))))
  (set cap.installed (map (/. F (ps F)) (append Driver Arithmetic))))

\\ Capture the live durable driver, including the TC1 rules it calls.
(set fh.*lib* (cn (nth 5 (value *argv*)) "/"))
(set fh.*root* "./")
(load "harness/common.shen")
(load "harness/tc1-durable-common.shen")

(define cap.term
  [] -> []
  [H | T] -> [(cap.term H) | (map (function cap.term) T)]
  X -> [object ["literal" X]] where (string? X)
  X -> [object ["integer" (str X)]] where (number? X)
  X -> (str X))

(define cap.save
  Path X -> (write-to-file (cn (nth 4 (value *argv*)) Path)
                            (json.stringify (cap.term X) [[depth-limit 256] [byte-limit 2097152]])))

(let A (json.parse (read-file-as-string (nth 3 (value *argv*))) [])
     I (dh.state-of-value A [tuple [int "X"] [int "Y"]])
     Defs (value cap.installed)
  (do (cap.save "/installed.json" Defs)
      (cap.save "/initial.json" I)))
