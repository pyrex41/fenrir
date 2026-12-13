\\ Frame ownership check for the reference-counting ARM64 emitter.
\\
\\ Runs on the assembly lines of one function body, after emission and before
\\ they are written, so it checks what the emitter actually decided.
\\
\\ An OWNING LOCATION is a pointer slot of the x19 frame or an owned-pointer
\\ register (x28 downwards). The emitter's contract is that such a location
\\ either holds a reference the frame must release, or is empty:
\\
\\   full   a reference was stored and has not been moved out
\\   empty  cleared (str xzr / mov R, xzr), or never written
\\
\\ Three rules, checked on every path through the body:
\\
\\   R1 read     a location is read, or moved out for use, only while full
\\   R2 store    a location is stored into only while empty
\\   R3 leave    at a return, a tail jump or a loop back-edge, every location is empty
\\
\\ Dropping an empty location is allowed (the drop sequence tests for null).
\\ Unwind exits are not checked: the unwind path releases whatever is left.
\\ A location whose address is passed to the runtime is not tracked.
\\
\\ What the rules do not cover: they follow locations, not heap objects. A
\\ reference copied without a dup and released twice through two different
\\ locations satisfies them. Object layout, field offsets and task switching
\\ are out of scope as well.

\\ ---------------------------------------------------------------------------
\\ Tokens
\\ ---------------------------------------------------------------------------

(define own.sep?
  C -> (element? C [" " "," "[" "]" "!"]))

(define own.tokens-h
  [] "" Acc -> (reverse Acc)
  [] Cur Acc -> (reverse [Cur | Acc])
  [C | Cs] Cur Acc -> (if (own.sep? C)
                          (own.tokens-h Cs "" (if (= Cur "") Acc [Cur | Acc]))
                          (own.tokens-h Cs (cn Cur C) Acc)))

(define own.tokens
  Line -> (own.tokens-h (explode Line) "" []))

(define own.number-h
  [] N -> N
  [C | Cs] N -> (own.number-h Cs (+ (* 10 N) (- (string->n C) 48))))

\\ "#24" -> 24
(define own.immediate
  Token -> (own.number-h (tl (explode Token)) 0))

(define own.last
  [X] -> X
  [_ | Xs] -> (own.last Xs))

(define own.but-last
  [_] -> []
  [X | Xs] -> [X | (own.but-last Xs)])

(define own.digits?
  [] -> false
  Cs -> (own.all-digits? Cs))

(define own.all-digits?
  [] -> true
  [C | Cs] -> (let N (string->n C) (and (>= N 48) (and (<= N 57) (own.all-digits? Cs)))))

(define own.prefix?
  [] _ -> true
  _ [] -> false
  [P | Ps] [C | Cs] -> (and (= P C) (own.prefix? Ps Cs)))

(define own.starts?
  Prefix Text -> (own.prefix? (explode Prefix) (explode Text)))

(define own.join-strings
  [] -> ""
  [S | Ss] -> (cn S (own.join-strings Ss)))

\\ ---------------------------------------------------------------------------
\\ Locations: x19 slot k is k; owned register x28 is Peak, x27 is Peak+1, ...
\\ ---------------------------------------------------------------------------

(define own.oreg-index
  "x28" -> 0 "x27" -> 1 "x26" -> 2 "x25" -> 3
  "x24" -> 4 "x23" -> 5 "x22" -> 6 "x21" -> 7
  _ -> -1)

(define own.oreg
  Token -> (let I (own.oreg-index Token)
             (if (and (>= I 0) (< I (value own.*oregs*))) (+ (value own.*peak*) I) -1)))

(define own.slot
  Token -> (let I (/ (own.immediate Token) 8)
             (if (and (integer? I) (< I (value own.*peak*))) I -1)))

(define own.location-name
  L -> (if (< L (value own.*peak*))
           (make-string "[x19, #~A]" (* 8 L))
           (make-string "x~A" (- 28 (- L (value own.*peak*))))))

(define own.slot-location
  [_ oreg R] -> (own.oreg R)
  [_ reg _] -> -1
  [_ word _] -> -1
  [Type I] -> (if (mg.pointer? Type) I -1)
  _ -> -1)

\\ ---------------------------------------------------------------------------
\\ Instructions: [Kind Target Effects]
\\   Kind    label | jump | branch | stop | pop | plain
\\   Effects list of [load L] [store L] [clear L] [escape L] [escape-all]
\\ ---------------------------------------------------------------------------

(define own.effect
  _ -1 -> []
  Kind L -> [[Kind L]])

(define own.store-or-clear
  "xzr" L -> (own.effect clear L)
  _ L -> (own.effect store L))

(define own.reads
  [] -> []
  ["x19" | Ts] -> [[escape-all] | (own.reads Ts)]
  [T | Ts] -> (append (own.effect load (own.oreg T)) (own.reads Ts)))

(define own.label?
  Token -> (= ":" (own.last (explode Token))))

(define own.label-name
  Token -> (own.join-strings (own.but-last (explode Token))))

(define own.instruction
  ["RC_POP_FRAME"] -> [pop "" []]
  ["UNLINK_ROOTS"] -> [plain "" []]
  ["ret"] -> [stop "" []]
  ["br" | _] -> [stop "" []]
  ["brk" | _] -> [stop "" []]
  ["b" L] -> [jump L []]
  ["cbz" R L] -> [branch L (own.reads [R])]
  ["cbnz" R L] -> [branch L (own.reads [R])]
  ["tbz" R _ L] -> [branch L (own.reads [R])]
  ["tbnz" R _ L] -> [branch L (own.reads [R])]
  [M L] -> [branch L []] where (own.starts? "b." M)
  [Token] -> [label (own.label-name Token) []] where (own.label? Token)
  ["str" R "x19" Off] -> [plain "" (own.store-or-clear R (own.slot Off))]
  ["stp" A B "x19" Off] ->
    [plain "" (append (own.store-or-clear A (own.slot Off))
                      (own.store-or-clear B (own.slot (make-string "#~A" (+ 8 (own.immediate Off))))))]
  ["ldr" _ "x19" Off] -> [plain "" (own.effect load (own.slot Off))]
  ["ldp" _ _ "x19" Off] ->
    [plain "" (append (own.effect load (own.slot Off))
                      (own.effect load (own.slot (make-string "#~A" (+ 8 (own.immediate Off))))))]
  ["add" _ "x19" Off] -> [plain "" (own.effect escape (own.slot Off))] where (own.starts? "#" Off)
  ["mov" D "xzr"] -> [plain "" (own.effect clear (own.oreg D))]
  ["mov" D S] -> [plain "" (append (own.reads [S]) (own.effect store (own.oreg D)))]
  [_ | Operands] -> [plain "" (own.reads Operands)]
  _ -> [plain "" []])

\\ ---------------------------------------------------------------------------
\\ States: one of empty | full | either | untracked per location
\\ ---------------------------------------------------------------------------

(define own.join-one
  X X -> X
  untracked _ -> untracked
  _ untracked -> untracked
  _ _ -> either)

(define own.join
  [] [] -> []
  [A | As] [B | Bs] -> [(own.join-one A B) | (own.join As Bs)])

(define own.get
  0 [S | _] -> S
  N [_ | Ss] -> (own.get (- N 1) Ss))

(define own.put
  0 V [untracked | Ss] -> [untracked | Ss]
  0 V [_ | Ss] -> [V | Ss]
  N V [S | Ss] -> [S | (own.put (- N 1) V Ss)])

(define own.untrack
  0 [_ | Ss] -> [untracked | Ss]
  N [S | Ss] -> [S | (own.untrack (- N 1) Ss)])

(define own.untrack-frame
  _ [] -> []
  I [S | Ss] -> [(if (< I (value own.*peak*)) untracked S) | (own.untrack-frame (+ I 1) Ss)])

(define own.initial
  I Count _ _ -> [] where (= I Count)
  I Count Full Exempt ->
    [(if (element? I Exempt) untracked (if (element? I Full) full empty))
     | (own.initial (+ I 1) Count Full Exempt)])

\\ ---------------------------------------------------------------------------
\\ Violations
\\ ---------------------------------------------------------------------------

(define own.report
  Rule L I -> (let V [Rule L I]
                (if (element? V (value own.*found*)) skip
                    (set own.*found* [V | (value own.*found*)]))))

(define own.rule-text
  read-empty -> "R1: reads a location that is empty on this path"
  read-either -> "R1: reads a location that is empty on some path"
  move-empty -> "R1: moves out of a location that is empty on this path"
  move-either -> "R1: moves out of a location that is empty on some path"
  store-full -> "R2: stores into a location that still holds a reference"
  store-either -> "R2: stores into a location that still holds a reference on some path"
  leave-full -> "R3: leaves the function with a reference still in a location"
  leave-either -> "R3: leaves the function with a reference still in a location on some path")

(define own.line-text
  I -> (if (> I (value own.*count*)) "end of body" (<-vector (value own.*lines*) I)))

(define own.describe
  [Rule L I] -> (make-string "~A: ~A, at body line ~A (~A)"
                             (own.rule-text Rule) (own.location-name L) I (own.line-text I)))

\\ ---------------------------------------------------------------------------
\\ Transfer
\\ ---------------------------------------------------------------------------

(define own.tokens-at
  I -> (if (> I (value own.*count*)) [] (<-vector (value own.*tokens*) I)))

(define own.effects-at
  I -> (if (> I (value own.*count*)) [] (hd (tl (tl (<-vector (value own.*code*) I))))))

\\ A load whose next instruction clears the same location moves the value out.
(define own.moves-out?
  L I -> (element? [clear L] (own.effects-at (+ I 1))))

\\ The inline drop sequence emitted by rc.drop-x0 starts with these four lines.
(define own.drop-follows?
  I -> (and (= (own.tokens-at I) ["cbz" "x0" "9f"])
            (and (= (own.tokens-at (+ I 1)) ["ldr" "w2" "x0" "#0"])
                 (and (= (own.tokens-at (+ I 2)) ["cbz" "w2" "9f"])
                      (= (own.tokens-at (+ I 3)) ["subs" "w2" "w2" "#1"])))))

(define own.check-load
  full _ _ -> skip
  untracked _ _ -> skip
  S L I -> (if (own.moves-out? L I)
               (if (own.drop-follows? (+ I 2)) skip
                   (own.report (if (= S empty) move-empty move-either) L I))
               (own.report (if (= S empty) read-empty read-either) L I)))

(define own.check-store
  empty _ _ -> skip
  untracked _ _ -> skip
  full L I -> (own.report store-full L I)
  either L I -> (own.report store-either L I))

(define own.apply
  [] State _ -> State
  [[load L] | Es] State I -> (do (own.check-load (own.get L State) L I) (own.apply Es State I))
  [[store L] | Es] State I -> (do (own.check-store (own.get L State) L I)
                                  (own.apply Es (own.put L full State) I))
  [[clear L] | Es] State I -> (own.apply Es (own.put L empty State) I)
  [[escape L] | Es] State I -> (own.apply Es (own.untrack L State) I)
  [[escape-all] | Es] State I -> (own.apply Es (own.untrack-frame 0 State) I))

(define own.check-leave
  [] _ _ -> done
  [full | Ss] L I -> (do (own.report leave-full L I) (own.check-leave Ss (+ L 1) I))
  [either | Ss] L I -> (do (own.report leave-either L I) (own.check-leave Ss (+ L 1) I))
  [_ | Ss] L I -> (own.check-leave Ss (+ L 1) I))

\\ ---------------------------------------------------------------------------
\\ Control flow
\\ ---------------------------------------------------------------------------

(define own.definitions
  I Count -> [] where (> I Count)
  I Count -> (let Ins (<-vector (value own.*code*) I)
               (if (= (hd Ins) label)
                   [[(hd (tl Ins)) I] | (own.definitions (+ I 1) Count)]
                   (own.definitions (+ I 1) Count))))

(define own.first-after
  _ _ [] -> -1
  Name I [[Name J] | Ds] -> J where (> J I)
  Name I [_ | Ds] -> (own.first-after Name I Ds))

(define own.last-before
  _ _ [] Found -> Found
  Name I [[Name J] | Ds] Found -> (own.last-before Name I Ds J) where (< J I)
  Name I [_ | Ds] Found -> (own.last-before Name I Ds Found))

(define own.named
  _ [] -> -1
  Name [[Name J] | _] -> J
  Name [_ | Ds] -> (own.named Name Ds))

\\ Index of the instruction a branch at I goes to, or -1 when it leaves the body.
(define own.target
  L I -> (let Cs (explode L)
              Suffix (own.last Cs)
              Stem (own.but-last Cs)
           (if (and (own.digits? Stem) (= Suffix "f"))
               (own.first-after (own.join-strings Stem) I (value own.*labels*))
               (if (and (own.digits? Stem) (= Suffix "b"))
                   (own.last-before (own.join-strings Stem) I (value own.*labels*) -1)
                   (own.named L (value own.*labels*))))))

\\ A jump out of the body: R3 applies unless it goes to an unwind path.
(define own.leave
  L State I -> skip where (own.starts? "Lunwind" L)
  L State I -> (own.check-leave State 0 I))

(define own.go
  L State I Work -> (let J (own.target L I)
                      (if (< J 0)
                          (do (own.leave L State I) Work)
                          [[J State] | Work])))

(define own.step
  I State Work ->
    (do (own.check-leave State 0 I) Work) where (> I (value own.*count*))
  I State Work ->
    (let Old (<-vector (value own.*states*) I)
         New (if (= Old none) State (own.join Old State))
      (if (= New Old)
          Work
          (let Ins (<-vector (value own.*code*) I)
               Kind (hd Ins)
               Target (hd (tl Ins))
               Stored (vector-> (value own.*states*) I New)
               After (own.apply (hd (tl (tl Ins))) New I)
            (if (= Kind jump) (own.go Target After I Work)
                (if (= Kind branch) (own.go Target After I [[(+ I 1) After] | Work])
                    (if (= Kind stop) Work
                        (if (= Kind pop) (do (own.check-leave After 0 I) Work)
                            [[(+ I 1) After] | Work]))))))))

(define own.run
  [] -> done
  [[I State] | Work] -> (own.run (own.step I State Work)))

\\ ---------------------------------------------------------------------------
\\ Entry point
\\ ---------------------------------------------------------------------------

(define own.fill
  _ [] _ -> done
  V [X | Xs] I -> (do (vector-> V I X) (own.fill V Xs (+ I 1))))

(define own.fill-none
  V I Count -> done where (> I Count)
  V I Count -> (do (vector-> V I none) (own.fill-none V (+ I 1) Count)))

(define own.locations
  [] -> []
  [S | Ss] -> (let L (own.slot-location S)
                (if (< L 0) (own.locations Ss) [L | (own.locations Ss)])))

(define own.messages
  [] -> []
  [V | Vs] -> [(own.describe V) | (own.messages Vs)])

\\ Body: assembly lines of one function body. Full: slots that hold an owned
\\ reference on entry. Exempt: slots the rules do not apply to.
\\ Returns the list of violation messages.
(define own.check-body
  Body Full Exempt Peak ORegs ->
    (let Count (length Body)
         P (set own.*peak* Peak)
         O (set own.*oregs* ORegs)
         N (set own.*count* Count)
         Lines (set own.*lines* (vector Count))
         Tokens (set own.*tokens* (vector Count))
         Code (set own.*code* (vector Count))
         States (set own.*states* (vector Count))
         TokenLists (map (function own.tokens) Body)
         F1 (own.fill Lines Body 1)
         F2 (own.fill Tokens TokenLists 1)
         F3 (own.fill Code (map (function own.instruction) TokenLists) 1)
         F4 (own.fill-none States 1 Count)
         Labels (set own.*labels* (own.definitions 1 Count))
         Found (set own.*found* [])
         Start (own.initial 0 (+ Peak ORegs) (own.locations Full) (own.locations Exempt))
         Run (own.run [[1 Start]])
      (own.messages (reverse (value own.*found*)))))

(set own.*mode* "off")
(set own.*log* [])
(set own.*functions* 0)

\\ Called by the emitter for each function body. Mode "error" rejects the
\\ program; "warn" records the findings for the caller to print.
(define own.check-function
  Id Name Body Full Exempt Peak ORegs ->
    (if (= (value own.*mode*) "off") skip
        (let Messages (own.check-body Body Full Exempt Peak ORegs)
             Counted (set own.*functions* (+ 1 (value own.*functions*)))
          (if (= Messages []) skip
              (let Text (make-string "ownership check failed in ~A: ~A~A" Name (hd Messages)
                                     (if (= (tl Messages) []) ""
                                         (make-string " (and ~A more)" (length (tl Messages)))))
                (if (= (value own.*mode*) "error")
                    (own.reject Id Text)
                    (set own.*log* (append (value own.*log*)
                                           (map (/. M (make-string "~A: ~A" Name M)) Messages)))))))))

(define own.reject
  Id Text ->
    (let Pos (trap-error (arm.lookup (mg.optional Id (value mg.*origins*) Id) (value arm.*positions*))
                         (/. E none))
         Line (if (= Pos none)
                  (make-string "~A: ~A~%" (value arm.*profile*) Text)
                  (make-string "~A:~A:~A: ~A: ~A~%" (arm.field "file" Pos) (arm.field "line" Pos)
                               (arm.field "column" Pos) (value arm.*profile*) Text))
      (do (write-to-file (value arm.*error*) Line) (error "~A" Text))))

(define own.log-lines
  [] -> ""
  [M | Ms] -> (cn M (cn (n->string 10) (own.log-lines Ms))))

\\ Write the warn-mode findings next to the output, for the launcher to print.
(define own.finish
  Output -> (if (= (value own.*log*) []) skip
                (write-to-file (cn Output ".ownership") (own.log-lines (value own.*log*)))))
