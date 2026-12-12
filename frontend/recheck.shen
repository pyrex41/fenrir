\\ Replay deliberately loads neither the elaborator nor search.
(set fh.*lib* (cn (hd (tl (value *argv*))) "/"))
(set fh.*root* (cn (hd (tl (tl (value *argv*)))) "/"))
(map (/. F (load (cn (value fh.*root*) F)))
     ["harness/common.shen" "typing/checker.shen" "typing/structure.shen"])

(define replay.check
  [ok A] V D -> (tc.check A V D)
  _ _ _ -> false)

(define replay.run
  [Path Profile] ->
    (let Get (/. File (read-file-as-string (cn Path File)))
         V (json.parse (Get "/input.json") [[byte-limit 1048576]])
         D (json.parse (Get "/proof.json") [[byte-limit 33554432] [depth-limit 256]])
         S (st.with-input (st.check-profile (Get "/artifact.json") Profile) V)
      (if (replay.check S V D) (output "checked~%") (shen-jit.exit 1))))

(replay.run (tl (tl (tl (value *argv*)))))
