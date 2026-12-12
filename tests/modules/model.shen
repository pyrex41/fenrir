\\ Run the same deterministic machine as fh.run. Project events while
\\ stepping so a long proof check need not allocate an entire trace.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(load (cn (value fh.*root*) "harness/common.shen"))

(define cases.steps
  S N Es -> [object ["execution" "Completed"] ["events" (reverse Es)]
                    ["detail" (fh.field "outcome" (hd Es))] ["steps" (str N)]]
    where (= (fh.phase S) terminal)
  _ 100000 _ -> (simple-error "UNKNOWN module model fuel exhausted")
  S N Es -> (let T (fh.model-step S)
                 More (map (function fh.event) (nth 3 T))
               (cases.steps (nth 2 T) (+ N 1) (append (reverse More) Es))))

(let D (nth 4 (value *argv*))
     A (json.parse (read-file-as-string (cn D "/artifact.json")) [[byte-limit 1048576] [depth-limit 128]])
     X (nth 5 (value *argv*))
     R (cases.steps (fh.state-input A [int X]) 0 [])
  (write-to-file (cn D "/observed.json") (json.stringify R [[byte-limit 1048576]])))
