\\ THORN derives an instruction-address witness including the helper call
\\ and saved link register. The independent checker fetches every word again.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])
(define req.load File -> (load (cn (nth 3 (value *argv*)) File)))
(req.load "/stlib/Lists/lists.shen")
(map (fn systemf) (external list))
(req.load "/stlib/Symbols/symbols1.shen")
(req.load "/stlib/Symbols/symbols2.shen")
(map (fn systemf) (external symbol))
(req.load "/thorn/datatypes.shen")
(req.load "/thorn/THORN20.shen")

(define req.signed
  V M -> (if (< (* 2 V) M) V (- V M)))

(define req.edge
  P 3596551104 -> [[all r [all s [all f [rq-edge P r s f r r s]]]]]
  P 2847898593 -> [[all r [all f [rq-edge P r vacant f (+ P 4) r [save r]]]]]
  P 2831252449 -> [[all r [all a [all f [rq-edge P r [save a] f (+ P 4) a vacant]]]]]
  P W -> (let D (req.signed (/ (shen-jit.bit-and W 16777184) 32) 524288)
            [[all r [all s [rq-edge P r s clear (+ P (* 4 D)) r s]]]
             [all r [all s [rq-edge P r s set-v (+ P 4) r s]]]])
    where (= (shen-jit.bit-and W 4278190111) 1409286151)
  P W -> (let Target (+ P (* 4 (req.signed (shen-jit.bit-and W 67108863) 67108864)))
              Link (if (> W 2147483647) (+ P 4) r)
            [[all r [all s [all f [rq-edge P r s f Target Link s]]]]])
    where (= (shen-jit.bit-and W 2080374784) 335544320)
  P _ -> [[all r [all s [all f [rq-edge P r s f (+ P 4) r s]]]]])

(define req.edges
  _ [] -> []
  P [W | Ws] -> (append (req.edge P (json.integer W)) (req.edges (+ P 4) Ws)))

(define req.path
  finish -> []
  [visit P Rest] -> [P | (req.path Rest)])

(define req.witness
  [thorn.eR [thorn.hypdisj [rq-walk P exit vacant V Trace]] | _] P V -> (req.path Trace)
  _ _ _ -> (error "no THORN path witness"))

(define req.search
  P V -> (let Goal [exists path [rq-walk P exit vacant V path]]
              Q (thorn.reverse-skolemise (thorn.desugar Goal))
              Ignore (set thorn.*show?* false)
              Deadline (set thorn.*timeout* (+ (get-time unix) 12))
              Proof (prolog? (thorn.solve (receive Q) Prf) (return Prf))
             (if (= Proof false) (error "UNKNOWN path") (req.witness Proof P V))))

(define req.prove
  [Entry Body Setter Helper] ->
    (let P (json.integer Entry)
         Edges (append (req.edges P Body) (req.edges (json.integer Setter) Helper))
         Depth (thorn.depth 40)
         K (kb-> [[all f [rq-walk exit exit vacant f finish]]
                 [all p [all r [all s [all f [all q [all a [all b [all t
                   [[[rq-edge p r s f q a b] & [rq-walk q a b f t]]
                     => [rq-walk p r s f [visit p t]]]]]]]]]]] | Edges])
      [(req.search P clear) (req.search P set-v)]))

(let Input (json.parse (read-file-as-string "words.json") [])
  (write-to-file "paths.json" (json.stringify (req.prove Input) [])))
