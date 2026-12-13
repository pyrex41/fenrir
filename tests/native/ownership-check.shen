\\ Cases for the frame ownership check (backends/arm64/ownership.shen).
\\ Run by tests/native/test-ownership-check.sh.

(set arm.*args* (tl (value *argv*)))
(module.set-path [(hd (value arm.*args*))])
(module.use [json])
(set oc.*backend* (hd (tl (value arm.*args*))))
(load (cn (value oc.*backend*) "/scalar.shen"))
(load (cn (value oc.*backend*) "/managed.shen"))
(load (cn (value oc.*backend*) "/ownership.shen"))

(set oc.*failed* 0)
(set oc.*cases* 0)

\\ Two x19 slots and one owned register (x28). Slot 0 is full on entry when Full is true.
(define oc.messages
  Full Body -> (own.check-body Body (if Full [["Tuple" 0]] []) [] 2 1))

(define oc.mentions?
  _ [] -> false
  Rule [M | Ms] -> (or (own.starts? Rule M) (oc.mentions? Rule Ms)))

(define oc.expect
  Name Rule Messages ->
    (let Counted (set oc.*cases* (+ 1 (value oc.*cases*)))
         Good (if (= Rule none) (= Messages []) (oc.mentions? Rule Messages))
      (if Good skip
          (do (set oc.*failed* (+ 1 (value oc.*failed*)))
              (output "FAIL ~A: expected ~A, got ~S~%" Name Rule Messages)))))

(set oc.*drop* ["cbz x0, 9f" "ldr w2, [x0, #0]" "cbz w2, 9f" "subs w2, w2, #1" "str w2, [x0, #0]" "9:"])

(oc.expect "store, move out, return" none
  (oc.messages false ["str x0, [x19, #0]" "ldr x0, [x19, #0]" "str xzr, [x19, #0]" "b Lreturn1"]))

(oc.expect "read after the value was moved out" "R1"
  (oc.messages true ["ldr x0, [x19, #0]" "str xzr, [x19, #0]" "ldr x1, [x19, #0]" "b Lreturn1"]))

(oc.expect "store over a live reference" "R2"
  (oc.messages true ["str x0, [x19, #0]" "ldr x0, [x19, #0]" "str xzr, [x19, #0]" "b Lreturn1"]))

(oc.expect "return with a live reference" "R3"
  (oc.messages true ["mov x0, #0" "b Lreturn1"]))

(oc.expect "tail jump with a live reference" "R3"
  (oc.messages true ["RC_POP_FRAME" "b Ldirect7"]))

(oc.expect "unwind exits are not checked" none
  (oc.messages true ["mov x1, #1" "bl Lreport3" "b Lunwind1"]))

(oc.expect "released on one path only" "R3"
  (oc.messages true (append ["cbz x1, 1f" "ldr x0, [x19, #0]" "str xzr, [x19, #0]"]
                            (append (value oc.*drop*) ["1:" "b Lreturn1"]))))

(oc.expect "released on both paths" none
  (oc.messages true (append ["cbz x1, 1f" "ldr x0, [x19, #0]" "str xzr, [x19, #0]"]
                            (append (value oc.*drop*)
                                    (append ["b Lreturn1" "1:" "ldr x0, [x19, #0]" "str xzr, [x19, #0]"]
                                            (append (value oc.*drop*) ["b Lreturn1"]))))))

(oc.expect "dropping an empty slot is allowed" none
  (oc.messages false (append ["ldr x0, [x19, #0]" "str xzr, [x19, #0]"]
                             (append (value oc.*drop*) ["b Lreturn1"]))))

(oc.expect "moving an empty slot into a field is not" "R1"
  (oc.messages false ["ldr x2, [x19, #0]" "str xzr, [x19, #0]" "str x2, [x0, #8]" "b Lreturn1"]))

(oc.expect "owned register read after it was cleared" "R1"
  (oc.messages false ["mov x28, x0" "mov x0, x28" "mov x28, xzr" "mov x1, x28" "b Lreturn1"]))

(oc.expect "owned register left full on a handler landing path" "R3"
  (oc.messages false ["mov x28, x0" "bl Lfn9" "cbnz x1, Lhandler4" "mov x0, x28" "mov x28, xzr"
                      "b Lhandler4finish" "Lhandler4:" "cmp x1, x2" "b.eq Lhandler4finish"
                      "b Lunwind1" "Lhandler4finish:" "b Lreturn1"]))

\\ The shape of the await bug: an inner sequence reuses the numeric label that an
\\ outer branch skips to, so one path arrives without the store having happened.
(oc.expect "numeric label captured by an inlined sequence" "R1"
  (oc.messages false ["cmp x1, #1" "b.ne 4f" "str x0, [x19, #0]" "cmp x5, x4" "b.ls 4f"
                      "mov x1, #3" "bl Lreport2" "b Lunwind1" "4:"
                      "ldr x2, [x19, #0]" "str xzr, [x19, #0]" "str x2, [x0, #8]" "b Lreturn1" "4:"
                      "b Lreturn1"]))

(oc.expect "a slot whose address goes to the runtime is not tracked" none
  (oc.messages true ["add x3, x19, #0" "bl fen_install_handler" "b Lreturn1"]))

\\ Error mode rejects through the same path as other backend refusals.
(set arm.*error* (cn (hd (tl (tl (value arm.*args*)))) "/rejected.error"))
(set arm.*positions* [])
(set arm.*profile* "ownership-test")
(set mg.*origins* [])
(set own.*mode* "error")
(oc.expect "error mode refuses the function" "ownership check failed in leaky"
  [(trap-error (do (own.check-function "1" "leaky" ["b Lreturn1"] [["Tuple" 0]] [] 2 1) "accepted")
               (/. E (error-to-string E)))])
(set own.*mode* "warn")
(oc.expect "warn mode records and continues" "leaky: R3"
  (do (own.check-function "1" "leaky" ["b Lreturn1"] [["Tuple" 0]] [] 2 1) (value own.*log*)))

(if (= (value oc.*failed*) 0)
    (output "ownership check: ~A cases passed~%" (value oc.*cases*))
    (error "ownership check: ~A of ~A cases failed" (value oc.*failed*) (value oc.*cases*)))
