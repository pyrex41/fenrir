(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* "./")
(load "harness/common.shen")
(load "harness/tc1-durable-common.shen")

(define req.run
  A [X Y] -> (let Run (dh.run A ["tuple" ["int" X] ["int" Y]] [replies] 128)
               (if (= (hd Run) "Completed") (nth 2 Run) (error "UNKNOWN request result"))))

(let Args (value *argv*)
     Artifact (json.parse (read-file-as-string (nth 3 Args)) [])
     Inputs (json.parse (read-file-as-string (nth 4 Args)) [])
     Runs (map (req.run Artifact) Inputs)
  (write-to-file (nth 5 Args) (json.stringify Runs [])))
