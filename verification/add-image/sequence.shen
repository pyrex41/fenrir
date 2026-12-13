\\ Shared sequent variables follow meta-spec prooflab/composition.
\\ Symbolic store terms describe a proposed proof, pending Rocq replay.
(datatype save-transfer
  _______________________________________
  [step Image Args [state R Guard M] P V] : (save.transfer [state R cleared [put M P V]]);)

(datatype save-composition
  [step I A [state R Guard M] [low P] [r1 R]] : (save.transfer Mid);
  [step I A Mid [high P] [r30 R]] : (save.transfer After);
  _______________________________________
  [pair I A P [state R Guard M]] : (save.plan Mid After);)

(define save.quote
  [X | Y] -> [cons (save.quote X) (save.quote Y)]
  X -> X)

(define save.derive
  X -> (shen.typecheck (save.quote X) [save.plan (protect Mid) (protect After)]))

(define save.check
  X Mid After -> (shen.typecheck (save.quote X) [save.plan (save.quote Mid) (save.quote After)]))

(define save.controls
  -> (let Input [pair image args p [state r initial m]]
          Mid [state r cleared [put m [low p] [r1 r]]]
          End [state r cleared [put [put m [low p] [r1 r]] [high p] [r30 r]]]
          Good (save.check Input Mid End)
       (if (and (not (= false Good))
                (and (= false (save.check Input [state r initial [put m [low p] [r1 r]]] End))
                (and (= Good (save.derive Input))
                     (and (= false (save.check Input Mid [state r cleared [put m [high p] [r30 r]]]))
                          (and (= false (save.check Input [state other cleared [put m [low p] [r1 r]]] End))
                               (= false (save.check Input Mid [state r cleared [put [put m [low p] [r1 r]] [low p] [r30 r]]])))))))
           checked
           (simple-error "unexpected stack composition"))))
