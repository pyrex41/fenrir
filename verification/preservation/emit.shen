\\ Capture the register/register add fragment in the three arm.trap contexts.
(load "backends/arm64/scalar.shen")
(load "backends/arm64/handlers.shen")
(define side.emit
  Kind Name ->
    (let File (open (cn (nth 2 (value *argv*)) Name) out)
      (do (set arm.*buffer* none) (set arm.*out* File)
          (set arm.*image-kind* Kind) (set arm.*sites* [])
          (arm.binary "add" "17") (close File))))
(side.emit standalone "/standalone.s")
(side.emit proof-expr "/expression.s")
(set arm.*buffer* [])
(set arm.*sites* [])
(set mg.*origins* [["17" "23"]])
(set mg.*unwind* "Lunwind")
(arm.binary "add" "17")
(let File (open (cn (nth 2 (value *argv*)) "/managed.s") out)
  (do (map (/. L (arm.ascii (cn L (n->string 10)) File)) (reverse (value arm.*buffer*)))
      (close File)))
