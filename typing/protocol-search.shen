\\ Untrusted sequent search for library rules. Rule bodies are quoted data,
\\ with no eval and no user-defined Shen predicates. The source checker
\\ independently reconstructs every ground premise and checks each proof.
(set pr.*rules* [])

\\ The goal is already quoted. A binder begins with $, never overlaps a
\\ rule name and never shadows another index in scope.
(define pr.bind
  X V X -> V
  X V [A | B] -> [(pr.bind X V A) | (pr.bind X V B)]
  _ _ Y -> Y)

(datatype fenrir-protocol
  let Goal (pr.bind X N Body)
  Goal : (pr.j D);
  ______________________________________________
  ["exists" X [N | Ns] Body] : (pr.j ["Witness" N D]);

  ["exists" X Ns Body] : (pr.j D);
  ______________________________________________
  ["exists" X [N | Ns] Body] : (pr.j D);

  A : (pr.j D);
  ______________________________________________
  ["or" A B] : (pr.j ["Left" D]);

  B : (pr.j D);
  ______________________________________________
  ["or" A B] : (pr.j ["Right" D]);

  if (= (+ (tc0.i64.small X) (tc0.i64.small Y)) (tc0.i64.small Z))
  ______________________________________________
  ["plus" X Y Z] : (pr.j ["Plus" X Y Z]);

  if (< (tc0.i64.small X) (tc0.i64.small Y))
  ______________________________________________
  ["lt" X Y] : (pr.j ["Lt" X Y]);

  ______________________________________________
  ["eq" X X] : (pr.j ["Eq" X]);

  if (= (+ (tc0.i64.small X) 1) (tc0.i64.small Y))
  ______________________________________________
  ["succ" X Y] : (pr.j ["Succ" X Y]);

  ______________________________________________
  ["member" X [X | Xs]] : (pr.j ["Here" X]);

  ["member" X Xs] : (pr.j D);
  ______________________________________________
  ["member" X [Y | Xs]] : (pr.j ["There" Y D]);

  ______________________________________________
  ["subset" [] Ys] : (pr.j ["Empty"]);

  ["member" X Ys] : (pr.j D);
  ["subset" Xs Ys] : (pr.j E);
  ______________________________________________
  ["subset" [X | Xs] Ys] : (pr.j ["Subset" D E]);

  A : (pr.j D);
  B : (pr.j E);
  ______________________________________________
  ["and" A B] : (pr.j ["And" D E]);

  let Body (ts.q (fh.assoc Name (value pr.*rules*)))
  Body : (pr.j D);
  ______________________________________________
  ["use" Name] : (pr.j ["Use" Name D]);)

(define pr.prove
  [Rules Goal] ->
    (let Installed (set pr.*rules* Rules)
         T (shen.typecheck (ts.q Goal) [pr.j (protect D)])
      (if (= T false) ["no-derivation"] ["derived" (ts.uq (nth 2 T))])))

(define pr.search
  [Budget Goals] ->
    (trap-error
      (do (maxinferences (+ (inferences) (tc0.i64.small Budget)))
          (map (function pr.prove) Goals))
      (/. E (if (ts.budget-error? (error-to-string E)) ["unknown"] (simple-error (error-to-string E))))))
