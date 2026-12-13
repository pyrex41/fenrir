\\ Adapt the enumerate-and-reject loop in prooflab/autodelta/search.shen.
(defprolog cube.pattern
  [] [] <--;
  [_ | Xs] [any | Ys] <-- (cube.pattern Xs Ys);
  [_ | Xs] [0 | Ys] <-- (cube.pattern Xs Ys);
  [_ | Xs] [1 | Ys] <-- (cube.pattern Xs Ys);)

(define cube.matches
  [] [] -> true
  [any | Ps] [_ | Xs] -> (cube.matches Ps Xs)
  [X | Ps] [X | Xs] -> (cube.matches Ps Xs)
  _ _ -> false)

(define cube.counter
  _ [] -> none
  P [Row | Rows] -> (if (cube.matches P Row) Row (cube.counter P Rows)))

(define cube.essential
  _ [] _ -> true
  Left [any | More] Bad -> (cube.essential [any | Left] More Bad)
  Left [X | More] Bad ->
    (and (not (= none (cube.counter (append (reverse Left) [any | More]) Bad)))
         (cube.essential [X | Left] More Bad)))

(define cube.visit
  P Good Bad ->
    (do (set cube.*count* (+ 1 (value cube.*count*)))
        (if (and (= none (cube.counter P Bad))
                 (and (not (= none (cube.counter P Good)))
                      (cube.essential [] P Bad)))
            (do (output "CUBE ~A~%" P) false)
            false)))

(define cube.search
  [] _ -> (output "UNKNOWN~%")
  Good Bad -> (let Reset (set cube.*count* 0)
                   All (prolog? (cube.pattern (receive (hd Good)) P)
                                (when (cube.visit P (receive Good) (receive Bad))))
                (output "COUNT ~A~%" (value cube.*count*))))
