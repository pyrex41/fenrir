\\ Use the executable machine, with a finite per-input step budget.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(load (cn (value fh.*root*) "harness/common.shen"))

(define diff.final
  [_ [terminal Outcome] | _] _ -> (fh.outcome Outcome)
  _ 0 -> (error "UNKNOWN: model budget exhausted")
  State Fuel -> (diff.final (hd (tl (fh.model-step State))) (- Fuel 1)))

(let Args (value *argv*)
     Artifact (json.parse (read-file-as-string (nth 4 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Inputs (json.parse (read-file-as-string (nth 5 Args)) [])
     Results (map (/. N (diff.final (fh.state-input Artifact [int N]) 100000)) Inputs)
  (write-to-file (nth 6 Args) (json.stringify Results [])))
