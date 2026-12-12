\\ Search is absent in print mode. The independent enumerator also uses
\\ this mode to check the concrete terms of each proposed substitution.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(load (cn (value fh.*root*) "harness/common.shen"))
(load (cn (value fh.*root*) "frontend/sketch.shen"))

(define sk.run
  "print" [Program Envs] -> (map (/. E (sk.print (sk.term Program E))) Envs)
  Mode Data -> (do (load (cn (value fh.*root*) "harness/synthesis.shen"))
                   (sy.run Mode Data)))

(let Path (nth 4 (value *argv*))
     Data (json.parse (read-file-as-string (cn Path "/request.json")) [[byte-limit 1048576] [depth-limit 64]])
     R (sk.run (nth 5 (value *argv*)) Data)
  (write-to-file (cn Path "/reply.json") (json.stringify R [[byte-limit 4194304] [depth-limit 64]])))
