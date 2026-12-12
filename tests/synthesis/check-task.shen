\\ Both generators pass the same byte, structure and derivation checks.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(map (/. F (load (cn (value fh.*root*) F))) ["harness/common.shen" "typing/validate.shen"])
(define cmp.result
  [valid _] -> (output "checked~%")
  [unknown Why] -> (output "UNKNOWN ~A~%" Why)
  Verdict -> (error "invalid generated program ~A" Verdict))
(cmp.result
  (tv.validate-profile (read-file-as-string (cn (nth 4 (value *argv*)) "/artifact.json"))
                        ["int" "0"] 2000000 (nth 5 (value *argv*))))
