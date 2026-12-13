\\ Conditional save proof. The sequent supplies the state transitions.
\\ THORN searches for proof terms over the allowed word and field facts.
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
(load "sequence.shen")

(define pair.unquote
  [cons X Y] -> [(pair.unquote X) | (pair.unquote Y)]
  X -> X)

(define pair.rules
  -> [[pair-fields initial given]
      [pair-kind gpr]
      [all g [all f [[pair-fields g f] => [pair-sp g [sp f]]]]]
      [all g [all q [[pair-quiet g q] => [pair-idle g [idle q]]]]]
      [all g [all a [all f [all i
        [[[pair-fields g f] & [pair-align a i]] => [pair-store g a [store f i]]]]]]]
      [all m [all h [all a [all s [all d [all z [all i
        [[[pair-store m a s] & [[pair-kind d] & [[pair-sp h z] & [pair-idle h i]]]]
          => [pair-run m h a [run s d z i]]]]]]]]]]
      [pair-word [high p] [r30 r] second]
      [pair-word [low p] [r1 r] first]
      [all f [[pair-fields initial f] => [pair-fields cleared [clear f]]]]
      [all g [all f [[pair-fields g f] => [pair-plain g [plain f]]]]]
      [all g [all f [[pair-fields g f] => [pair-quiet g [quiet f]]]]]
      [all a [all v [all w [[pair-word a v w] => [pair-align a [aligned w]]]]]]
      [all g [all h [all a [all v [all b [all c [all i [all w [all t
        [[[pair-plain g b] & [[pair-quiet h c] & [[pair-align a i] &
          [[pair-word a v w] & [pair-translation g a h t]]]]] =>
         [pair-write g a v h [step b c i w t]]]]]]]]]]]]])

(define pair.find
  Goal -> (let Q (thorn.reverse-skolemise (thorn.desugar [exists evidence Goal]))
               Proof (prolog? (thorn.solve (receive Q) Tree) (return Tree))
            (pair.extract Proof)))

(define pair.extract
  [thorn.eR [thorn.hypdisj Goal] | _] -> (hd (reverse Goal))
  false -> unknown
  X -> (error "unexpected derivation ~A" X))

(define pair.edge
  [state R G M] [state R H [put M A V]] ->
    (let Proof (pair.find [pair-write G A V H evidence])
      [write [state R G M] [state R H [put M A V]] Proof]))

(define pair.finish
  [state R M _] [state R H [put _ A _]] -> (pair.find [pair-run M H A evidence]))

(define pair.run
  [save.plan Mid End] ->
    (let Start [state r initial m]
         M (pair.unquote Mid)
         E (pair.unquote End)
      [linked (pair.edge Start M) (pair.edge M E) (pair.finish M E)]))

(define pair.strings
  [] -> []
  [X | Y] -> [(pair.strings X) | (pair.strings Y)]
  X -> (str X))

(define pair.search
  Plan Extra -> (let K (kb-> (append (pair.rules) Extra)) (pair.run Plan)))

(let Show (set thorn.*show?* false)
     Deadline (set thorn.*timeout* (+ (get-time unix) 15))
     Depth (thorn.depth 30)
     Plan (save.derive [pair image args p [state r initial m]])
     Bare (pair.search Plan [])
     Diagnostic (pair.search Plan
       [[all g [all a [all h [pair-translation g a h [open g a h]]]]]])
     Conditional (pair.search Plan
       [[pair-translation initial [low p] cleared tlo]
        [pair-translation cleared [high p] cleared thi]])
  (output "PAIR ~A~%" (json.stringify (pair.strings [Bare Diagnostic Conditional]) [])))
