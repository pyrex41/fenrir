\\ Execute a bounded input and schedule with the existing machine. Decisions
\\ about which runnable task to pick are outside the machine.
(set fh.*lib* (cn (hd (tl (value *argv*))) "/"))
(set fh.*root* (cn (hd (tl (tl (value *argv*)))) "/"))
(map (/. F (load (cn (value fh.*root*) F)))
     ["harness/common.shen" "harness/tc1-task-common.shen" "frontend/tasks.shen"])

(define fe.finish
  _ Message -> (simple-error Message))

(define trace.tasks
  [Prog Initial] Choices Fuel ->
    (let R (fh.task-run Prog Initial Choices Fuel)
         Steps (nth 3 R)
      [object ["execution" (hd R)] ["detail" (nth 2 R)] ["steps" Steps] ["production" (fh.production? Steps)]]))

(define trace.single
  [Status Steps] -> [object ["execution" Status] ["detail" (if (= Status "Completed") (fh.model-outcome Steps) [])]
                            ["steps" Steps]])

(define trace.run
  [Path Profile] ->
    (let Get (/. File (json.parse (read-file-as-string (cn Path File)) [[byte-limit 1048576] [depth-limit 129]]))
         A (Get "/artifact.json")
         Options (Get "/trace-input.json")
         Fuel (tc0.i64.small (fh.field "fuel" Options))
         Input [int (fh.field "integer" Options)]
         Limits (fe.native-profile Profile)
         R (if (element? (fh.field "schema_version" A) ["tc1-task-demo/1" "tc1-time-demo/1"])
               (trace.tasks (fh.task-program-input A Input) (fh.field "choices" Options) Fuel)
               (trace.single (fh.run (fh.state-input A Input) Fuel 0 [])))
      (write-to-file (cn Path "/trace.json") (json.stringify R [[byte-limit 16777216] [depth-limit 128]]))))

(trace.run (tl (tl (tl (value *argv*)))))
