\\ Only for the checked request profile. Input is the dual-validated artifact.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json buffer])
(load "backends/arm64/scalar.shen")

\\ Derive each source value's incoming register. Projections are pure
\\ register aliases. Only direct parameter projections and one final Add
\\ are admitted. Binder identities are checked by the frontend.
(datatype request-registers
  ________________________________________
  ["project" I ["var" J Param] "0"] : (req.loc Param G "x1");

  ________________________________________
  ["project" I ["var" J Param] "1"] : (req.loc Param G "x0");

  ________________________________________
  ["var" I V] : (req.loc P [[V R] | G] R);

  if (not (= V W))
  ["var" I V] : (req.loc P G R);
  ________________________________________
  ["var" I V] : (req.loc P [[W S] | G] R);

  A : (req.loc P G R);
  Body : (req.add P [[V R] | G] Site L H);
  ________________________________________
  ["let" I V A Body] : (req.add P G Site L H);

  A : (req.loc P G L);
  B : (req.loc P G H);
  ________________________________________
  ["prim" Site "add" A B] : (req.add P G Site L H);)

(define req.quote
  [X | Xs] -> [cons (req.quote X) (req.quote Xs)]
  X -> X)

(define req.derive
  F -> (let P (arm.field "parameter_id" F)
            E (req.quote (arm.field "body" F))
            T (shen.typecheck E [req.add P [] (protect Site) (protect L) (protect H)])
         (if (= T false) (error "unsupported request") (tl (tl (tl T)))))
    where (and (= (arm.field "argument_type" F) ["Tuple" "I64" "I64"])
               (and (= (arm.field "result_type" F) "I64")
                    (= (arm.field "effects" F) [])))
  _ -> (error "expected pure pair entry"))

(define req.emit
  [Id "x1" "x0"] Positions ->
    (do (arm.lines [".text" ".p2align 2" ".globl fenrir_entry" "fenrir_entry:" "mov x9, sp"])
        (arm.binary "add" Id)
        (arm.lines ["movz x1, #0" "ret"])
        (map (fn arm.report) Positions))
  _ _ -> (error "wrong operand layout"))

(let Args (value *argv*)
     Artifact (json.parse (read-file-as-string (nth 3 Args)) [])
     Fs (arm.field "functions" Artifact)
     Entry (if (and (= 1 (length Fs)) (= (arm.field "entry" Artifact) (arm.field "name" (hd Fs))))
               (hd Fs) (error "expected a single request entry"))
     Proof (req.derive Entry)
     File (open (nth 4 Args) out)
  (do (set arm.*buffer* none) (set arm.*out* File)
      (set arm.*image-kind* standalone) (set arm.*entry* "fenrir_entry")
      (set arm.*sites* [])
      (req.emit Proof (arm.field "source_map" Artifact))
      (close File)
      (write-to-file (nth 5 Args) (json.stringify Proof []))))
