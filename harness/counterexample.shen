\\ Bounded inverse rules for one target history. Work from the last
\\ obligation back to the initial bindings. The model must still demonstrate
\\ the actual waiter removal. Each alternative is a surface program.
(set fh.*lib* (cn (hd (tl (value *argv*))) "/"))
(set fh.*root* (cn (hd (tl (tl (value *argv*)))) "/"))
(load (cn (value fh.*root*) "harness/common.shen"))
(load (cn (value fh.*root*) "harness/tc1-generate.shen"))

(define ce.invert
  [removed C] N -> (ce.invert [abandon C "(perform Stop stop n)"] (- N 1)) where (> N 0)
  [abandon C B] N -> (ce.invert [waiting C (make-string "(do yield ~A)" B)] (- N 1)) where (> N 0)
  [waiting C B] N -> (ce.invert [scoped C (make-string "(let worker (spawn (lambda (_ : Unit) (receive ~A))) ~A)" C B)] (- N 1)) where (> N 0)
  [scoped C B] N -> (ce.invert [fresh C (make-string "(handle Stop ((stop x k) -> (do (discontinue k) (emit c#34;afterc#34; x) 42)) (scope ~A))" B)] (- N 1)) where (> N 0)
  [fresh C B] N -> (map (/. Cap (make-string "(effect Stop (stop I64 --> I64))~%(define main {I64 --> I64}~%  n -> (let ~A (channel I64 ~A)~%         ~A))~%" C Cap B)) [2 1]) where (> N 0)
  _ _ -> [])

(define ce.forward
  [Name Artifact Nodes _ Helpers] ->
    [object ["nodes" (str (+ Nodes Helpers))] ["program" Artifact]])

(let Start (clock.monotonic)
     Forward (hd (fh.g-programs "forward" 0 64 (fh.g-seed 0) []))
     Middle (clock.monotonic)
     Backward (ce.invert [removed "c"] 5)
     End (clock.monotonic)
  (write-to-file (nth 4 (value *argv*))
    (json.stringify [object ["forward" (map (function ce.forward) Forward)] ["backward" Backward]
                            ["forward_ms" (str (- Middle Start))] ["backward_ms" (str (- End Middle))]] [[byte-limit 2097152]])))
