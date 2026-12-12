\\ Independent phase timings for tests/typing/matrix.mjs. All times use
\\ clock.monotonic (ms). Excludes file reading and driver startup.
(set fh.*lib* (cn (hd (tl (value *argv*))) "/"))
(set fh.*root* (cn (hd (tl (tl (value *argv*)))) "/"))
(load (cn (value fh.*root*) "harness/common.shen"))
(define phases.run
  [Path Report Profile] ->
    (let Text (read-file-as-string Path)
         V (fh.field "input" (json.parse (read-file-as-string Report) []))
         Start (clock.monotonic)
         Loaded (load (cn (value fh.*root*) "typing/validate.shen"))
         T1 (clock.monotonic)
         Structure (st.with-input (st.check-profile Text Profile) V)
         T2 (clock.monotonic)
         A (if (= (hd Structure) ok) (hd (tl Structure)) (error "structure: ~A" Structure))
         D (ts.derive A V 2000000)
         T3 (clock.monotonic)
         Checked (tv.checked A V D)
         T4 (clock.monotonic)
      (if (= (hd Checked) valid)
          (output "~A~%" (json.stringify [object ["load" (str (- T1 Start))] ["structure" (str (- T2 T1))]
                                                   ["search" (str (- T3 T2))] ["checker" (str (- T4 T3))]] []))
          (error "failed: ~A" Checked))))
(phases.run (tl (tl (tl (value *argv*)))))
