\\ Closed surface combinators. No evaluation of sketch data or library code.
\\ Both synthesis and fixed replay use this printer, which knows no goals.
(define sk.term
  [] _ -> []
  [H | T] Env -> [(sk.term H Env) | (sk.term T Env)]
  (@s "$" Name) Env -> (fh.assoc Name Env)
  Literal _ -> Literal)

(define sk.sends
  0 _ -> ""
  N V -> (cn (make-string "(send q ~A) " V) (sk.sends (- N 1) V)))

(define sk.share
  Ty Item Empty LabelA LabelB Capacity Count Phase ->
    (let Launch "(spawn (lambda (_ : Unit) (take q)))"
         Fill (make-string "~A(close q)" (sk.sends (tc0.i64.small Count) Item))
         Collect (make-string "(let b (take q)~%               (match (await a)~%                 ((Ok x) -> (do (emit c#34;~Ac#34; x) (emit c#34;~Ac#34; b) (tuple x b)))~%                 (Cancelled -> (tuple ~A b))~%                 ((Failed err) -> (tuple ~A b))))" LabelA LabelB Empty Empty)
         Body (if (= Phase "closed")
                  (make-string "(do ~A~%           (let a ~A~%             ~A))" Fill Launch Collect)
                  (make-string "(let a ~A~%           (do ~A~%             ~A))" Launch Fill Collect))
      (make-string "(datatype ~A ~A ~A)~%~%(define take {(Channel ~A) --> ~A}~%  q -> (match (receive q) ((Item x) -> x) (End -> ~A)))~%~%(define main {I64 --> (Tuple ~A ~A)}~%  n -> (let q (channel ~A ~A)~%         ~A))~%" Ty Item Empty Ty Ty Empty Ty Ty Ty Capacity Body)))

(define sk.scope
  Worker Pause Finish ->
    (let Work (if (= Worker "yield") "yield" "(receive q)")
         Stop (if (= Pause "none") "(perform Stop stop n)" "(do yield (perform Stop stop n))")
         Action (if (= Finish "resume") "(resume k x)" "(discontinue k)")
      (make-string "(effect Stop (stop I64 --> I64))~%(define main {I64 --> I64}~%  n -> (let q (channel I64 1)~%         (handle Stop~%           ((stop x k) -> (do ~A (emit c#34;afterc#34; x) 42))~%           (scope (let worker (spawn (lambda (_ : Unit) (do ~A (emit c#34;childc#34; 7) 9)))~%                    ~A)))))~%" Action Work Stop)))

(define sk.expr
  [Op L R] -> (make-string "(~A ~A ~A)" Op (sk.expr L) (sk.expr R))
  S -> S)

(define sk.print
  ["share" Ty Item Empty A B Cap N Phase] -> (sk.share Ty Item Empty A B Cap N Phase)
  ["scope" Worker Pause Finish] -> (sk.scope Worker Pause Finish)
  ["return" E] -> (make-string "(define main {I64 --> I64}~%  input -> ~A)~%" (sk.expr E)))
