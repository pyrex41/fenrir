\\ Capture the installed checker and ownership rules in a fresh JIT.
(load "typing/checker.shen")
(load "backends/arm64/perceus.shen")
(set side.bodies (map (/. F (ps F)) [tc.same-lengths? pc.size-class pc.size-class-bytes pc.size-class-fields]))
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])
(define side.encode
  [] -> []
  [H | T] -> [(side.encode H) | (map (function side.encode) T)]
  X -> [object ["literal" X]] where (string? X)
  N -> [object ["integer" (str N)]] where (number? N)
  X -> (str X))
(write-to-file (nth 3 (value *argv*))
  (json.stringify (map (function side.encode) (value side.bodies)) [[depth-limit 128]]))
