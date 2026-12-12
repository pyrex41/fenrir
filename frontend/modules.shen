\\ Data-only module expansion. The same positioned reader and effect fixed
\\ point as ordinary source are used. No client data is evaluated as Shen.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(map (/. F (load (cn (value fh.*root*) F)))
     ["harness/common.shen" "frontend/reader.shen"])

(define ml.datum
  [K L C Ds] -> [(str K) (str L) (str C) (map (function ml.datum) Ds)] where (element? K [list brace])
  [str L C Os] -> ["str" (str L) (str C) (map (function str) Os)]
  [K L C X] -> [(str K) (str L) (str C) X])

\\ Substitute closed types and splice one finite effect set. A substituted
\\ tree is never visited again, so no implementation name can capture it.
(define ml.subst
  [] _ _ -> []
  ["!" "$e"] _ [] -> []
  ["!" "$e"] _ Effects -> ["!" | Effects]
  [X | Xs] Env Effects -> [(ml.subst X Env Effects) | (ml.subst Xs Env Effects)]
  "$A" Env _ -> (fh.assoc "$A" Env)
  (@s "S" "e" "l" "f" "." N) Env _ -> (fh.assoc N Env)
  X _ _ -> X)

(define ml.expand
  [Term Env Es] -> (ml.subst Term Env Es))

(define ml.run
  "read" Files -> (map (/. F (map (function ml.datum) (fe.read (read-file-as-bytelist F)))) Files)
  "expand" Jobs -> (map (function ml.expand) Jobs)
  "infer" [File] -> (do (load (cn (value fh.*root*) "frontend/elaborate.shen"))
                        (fe.elaborate "probe.fen" "probe" (read-file-as-bytelist File))))

(define ml.diagnostic
  [L C Msg] _ -> (make-string "~A:~A ~A" L C Msg)
  _ E -> (error-to-string E))

(let Path (nth 4 (value *argv*))
     Request (json.parse (read-file-as-string (cn Path "/modules.json")) [[byte-limit 2097152] [depth-limit 192]])
     R (trap-error (ml.run (nth 5 (value *argv*)) Request)
                   (/. E (simple-error (ml.diagnostic (value fe.*diagnostic*) E))))
  (write-to-file (cn Path "/result.json") (json.stringify R [[byte-limit 4194304] [depth-limit 256]])))
