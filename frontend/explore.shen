\\ Bounded depth-first enumeration of production schedules. A branch owns
\\ its immutable model state and reversed prefix. Only tm.step takes a step.
(set fh.*lib* (cn (hd (tl (value *argv*))) "/"))
(set fh.*root* (cn (hd (tl (tl (value *argv*)))) "/"))
(map (/. F (load (cn (value fh.*root*) F)))
     ["harness/common.shen" "harness/tc1-task-common.shen" "frontend/tasks.shen"])
(define fe.finish _ Message -> (simple-error Message))

(define ex.options
  M [] -> (tm.runnable M)
  M [S | _] -> (let Id (fh.field "task" S)
                    Choices (tm.runnable M)
                 (if (or (fh.field "point" S) (not (element? Id Choices))) Choices [Id])))

(define ex.summary
  [Status Detail] Prefix ->
    (let Steps (reverse Prefix)
      (if (fh.production? Steps)
          [object ["choices" (map (/. S (fh.field "task" S)) Steps)]
                  ["execution" Status] ["detail" Detail]
                  ["events" (fh.task-events Steps)]]
          (simple-error "non-production witness"))))

(define ex.result
  Done Count Forks Cuts Complete ->
    [object ["paths" (reverse Done)] ["transitions" (str Count)] ["forks" (str Forks)]
            ["cutoffs" (str Cuts)] ["complete" (and Complete (= Cuts 0))]])

(define ex.walk
  _ [] _ _ _ Done Count Forks Cuts -> (ex.result Done Count Forks Cuts true)
  _ _ _ 0 _ Done Count Forks Cuts -> (ex.result Done Count Forks Cuts false)
  P [[M Prefix Depth] | Stack] Fuel Paths Budget Done Count Forks Cuts ->
    (let Footer (fh.task-footer M)
      (cond ((cons? Footer) (ex.walk P Stack Fuel (- Paths 1) Budget [(ex.summary Footer Prefix) | Done] Count Forks Cuts))
            ((>= Depth Fuel) (ex.walk P Stack Fuel (- Paths 1) Budget Done Count Forks (+ Cuts 1)))
            (true (let Options (ex.options M Prefix)
                       N (length Options)
                    (if (> (+ Count N) Budget) (ex.result Done Count Forks Cuts false)
                        (ex.walk P (append (map (/. I (ex.child P M I Prefix Depth)) Options) Stack)
                                 Fuel Paths Budget Done (+ Count N) (if (> N 1) (+ Forks 1) Forks) Cuts)))))))

(define ex.child
  P M I Prefix Depth -> (let R (tm.step P M I)
                          [(nth 2 R) [(fh.task-record Depth I R) | Prefix] (+ Depth 1)]))

(define ex.run
  [Path Profile] ->
    (let Get (/. File (json.parse (read-file-as-string (cn Path File)) [[byte-limit 1048576] [depth-limit 129]]))
         A (Get "/artifact.json")
         Opts (Get "/bounds.json")
         Limit (/. Key (tc0.i64.small (fh.field Key Opts)))
         Limits (fe.native-profile Profile)
         Program (fh.task-program-input A [int (fh.field "integer" Opts)])
         R (ex.walk (hd Program) [[(nth 2 Program) [] 0]] (Limit "fuel") (Limit "paths") (Limit "budget") [] 0 0 0)
      (write-to-file (cn Path "/exploration.json") (json.stringify R [[byte-limit 16777216] [depth-limit 128]]))))

(ex.run (tl (tl (tl (value *argv*)))))
