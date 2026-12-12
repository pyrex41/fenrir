\\ Pure RC scalar boundary. Every proposal requires independent validation.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])
(set ar.*dir* (cn (nth 3 (value *argv*)) "/"))
(map (/. S (load (cn (value ar.*dir*) (cn S ".shen"))))
     ["scalar" "managed" "tasks" "handlers" "arguments" "constants" "perceus" "rc-emit"])

(define ar.regs
  -> ["x0" "x1" "x2" "x3" "x4" "x5" "x6" "x7" "x8" "x9" "x10" "x11" "x12" "x13"
      "x19" "x20" "x21" "x22" "x23"])

(define ar.reg
  [_ R] -> R)

(define ar.take
  [] _ -> (error "no free register")
  [R | Rs] Busy -> (if (element? R Busy) (ar.take Rs Busy) R))

(define ar.new
  Busy -> (ar.take (ar.regs) Busy))

(define ar.uniq
  [] -> []
  [X | Xs] -> (if (element? X Xs) (ar.uniq Xs) [X | (ar.uniq Xs)]))

(define ar.keep
  Vars Env K -> (ar.uniq (append (map (/. V (ar.reg (arm.lookup V Env))) Vars) K)))

(define ar.move
  R R -> done
  D S -> (arm.line (make-string "mov ~A, ~A" D S)))

(define ar.save
  [] -> done
  [A] -> (arm.line (make-string "str ~A, [sp, #-16]!" A))
  [A B | More] -> (do (arm.line (make-string "stp ~A, ~A, [sp, #-16]!" A B))
                      (ar.save More)))

(define ar.restore
  [] -> done
  [A] -> (arm.line (make-string "ldr ~A, [sp], #16" A))
  [A B | More] -> (do (ar.restore More)
                      (arm.line (make-string "ldp ~A, ~A, [sp], #16" A B))))

(define ar.copies
  _ [] -> []
  I [R | Rest] ->
    (let D (make-string "x~A" I) More (ar.copies (+ I 1) Rest)
      (if (= R D) More [[D R] | More])))

(define ar.ready
  [] _ -> none
  [[D R] | Rest] Sources -> (if (element? D Sources) (ar.ready Rest Sources) [D R]))

\\ No argument copy may overwrite a still needed source. Break cycles
\\ through x25, which is never itself allocated to a live value.
(define ar.parallel
  [] -> done
  Copies -> (let Ready (ar.ready Copies (map (/. Pair (hd (tl Pair))) Copies))
             (if (= Ready none)
                 (let D (hd (hd Copies))
                   (do (ar.move "x25" D)
                       (ar.parallel (map (/. P (if (= (hd (tl P)) D) [(hd P) "x25"] P)) Copies))))
                 (do (ar.move (hd Ready) (hd (tl Ready)))
                     (ar.parallel (pc.remove Ready Copies))))))

(define ar.call
  Label Args T K true -> (do (ar.parallel (ar.copies 0 (map (function ar.reg) Args)))
                              (arm.line (cn "b " Label)) T)
  Label Args T K false ->
    (let Saved (if (mg.pointer? T) ["x30" | K] ["x27" "x30" | K])
         D (ar.new K)
      (do (arm.lines ["cmp sp, x24" "b.lo LregionExit"])
          (ar.save Saved)
          (ar.parallel (ar.copies 0 (map (function ar.reg) Args)))
          (arm.line (cn "bl " Label))
          (ar.move D "x0")
          (ar.restore Saved) [T D])))

(define ar.actuals
  [] _ _ -> []
  [E | Es] Env K ->
    (let S (ar.expr E Env (ar.keep (pc.free-list Es) Env K))
      [S | (ar.actuals Es Env (ar.uniq [(ar.reg S) | K]))]))

(define ar.arguments
  Name ["tuple" _ | Es] -> Es where (not (= none (arm.lookup Name (value mg.*shapes*))))
  Name E -> [E] where (= none (arm.lookup Name (value mg.*shapes*)))
  _ _ -> (error "boxed tuple call"))

(define ar.invoke
  Name Arg Env K Tail ->
    (let F (arm.lookup Name (value mg.*functions*))
         Args (ar.actuals (ar.arguments Name Arg) Env K)
         Id (arm.field "id" F) Bits (mg.optional Id (value ar.*bits*) none)
      (if (= Bits none)
          (ar.call (cn "LregionFn" Id) Args (arm.field "result_type" F) K Tail)
          (let S (ar.bit Bits Args (ar.new K))
            (if Tail (ar.finish S tail) S)))))

(define ar.bit
  Kind [["I64" X] ["I64" Y]] D ->
    (do (arm.lines [(make-string "tbnz ~A, #63, LregionExit" X)
                    (make-string "cmp ~A, #0" Y) "b.le LregionExit"
                    (make-string "sub x25, ~A, #1" Y) (make-string "tst x25, ~A" Y)
                    "b.ne LregionExit"])
        (if (= Kind "test")
            (do (arm.lines [(make-string "tst ~A, ~A" X Y)
                            (make-string "cset ~A, ne" D)]) ["Bool" D])
            (do (arm.line (make-string "orr ~A, ~A, ~A" D X Y)) ["I64" D]))))

(define ar.address
  D L -> (if (= "_fenrir_entry" (value arm.*entry*))
             (arm.lines [(make-string "adrp ~A, ~A@PAGE" D L)
                         (make-string "add ~A, ~A, ~A@PAGEOFF" D D L)])
             (arm.lines [(make-string "adrp ~A, ~A" D L)
                         (make-string "add ~A, ~A, :lo12:~A" D D L)])))

(define ar.fields
  [] 0 _ -> done
  [] 1 Offset -> (arm.line (make-string "str xzr, [x27, #~A]" Offset))
  [] N Offset -> (do (arm.line (make-string "stp xzr, xzr, [x27, #~A]" Offset))
                     (ar.fields [] (- N 2) (+ Offset 16)))
  [[_ A]] N Offset -> (do (arm.line (make-string "str ~A, [x27, #~A]" A Offset))
                         (ar.fields [] (- N 1) (+ Offset 8)))
  [[_ A] [_ B] | Ss] N Offset ->
    (do (arm.line (make-string "stp ~A, ~A, [x27, #~A]" A B Offset))
        (ar.fields Ss (- N 2) (+ Offset 16))))

(define ar.allocate
  T Tag Ss D ->
    (let SC (pc.size-class (length Ss)) Size (pc.size-class-bytes SC)
         Flags (+ (mg.mask Ss) (* (+ SC 8) 256))
      (do (arm.lines [(make-string "add x25, x27, #~A" Size)
                      "cmp x25, x28" "b.hi LregionExit"
                      (make-string "movz x26, #~A, lsl #32" Tag)
                      (make-string "movk x26, #~A, lsl #48" Flags)
                      "str x26, [x27]"])
          (ar.fields Ss (pc.size-class-fields SC) 8)
          (ar.move D "x27") (ar.move "x27" "x25") [T D])))

(define ar.construct
  ["construct" Id Name Variant | Es] Env K ->
    (let T ["Data" Name] D (ar.new K) Literal (mg.static ["construct" Id Name Variant | Es])
      (if (= Literal none)
          (ar.allocate T (hd (mg.variant Variant T)) (ar.actuals Es Env K) D)
          (do (ar.address D (ar.reg Literal)) [T D]))))

\\ Short byte values have 32 readable and initialized bytes from offset 16.
\\ The second copy starts exactly at the first length, so it can end at
\\ offset 80. Only the first combined-length bytes can be observed.
(define ar.copy32
  X Base ->
    (arm.lines [(make-string "ldp x25, x26, [~A, #16]" X)
                (make-string "stp x25, x26, [~A, #16]" Base)
                (make-string "ldp x25, x26, [~A, #32]" X)
                (make-string "stp x25, x26, [~A, #32]" Base)]))

(define ar.concat
  A B D ->
    (do (arm.lines [(make-string "ldr x14, [~A, #8]" A)
                    (make-string "ldr x15, [~A, #8]" B)
                    "add x15, x14, x15" "cmp x15, #32" "b.hi LregionExit"
                    "add x25, x27, #80" "cmp x25, x28" "b.hi LregionExit"
                    "movz x26, #65533, lsl #32" "movk x26, #2816, lsl #48"
                    "stp x26, x15, [x27]" "add x14, x27, x14"])
        (ar.copy32 A "x27") (ar.copy32 B "x14")
        (ar.move D "x27") (arm.line "add x27, x27, #80") ["Bytes" D]))

(define ar.checked
  Op X Y D -> (do (arm.line (make-string "~A ~A, ~A, ~A" Op D X Y))
                  (arm.line "b.vs LregionExit") ["I64" D]))

(define ar.binary
  "add" X Y D -> (ar.checked "adds" X Y D)
  "sub" X Y D -> (ar.checked "subs" X Y D)
  "mul" X Y D ->
    (do (arm.lines [(make-string "smulh x25, ~A, ~A" X Y)
                    (make-string "mul ~A, ~A, ~A" D X Y)
                    (make-string "cmp x25, ~A, asr #63" D) "b.ne LregionExit"]) ["I64" D])
  "div" X Y D ->
    (do (arm.lines [(make-string "cbz ~A, LregionExit" Y)
                    (make-string "cmn ~A, #1" Y) "b.ne 1f"
                    (make-string "negs xzr, ~A" X) "b.vs LregionExit" "1:"
                    (make-string "sdiv ~A, ~A, ~A" D X Y)]) ["I64" D])
  "bytes_index" X Y D ->
    (do (arm.lines [(make-string "ldr x25, [~A, #8]" X)
                    (make-string "cmp ~A, x25" Y) "b.hs LregionExit"
                    (make-string "add x25, ~A, #16" X)
                    (make-string "ldrb w25, [x25, ~A]" Y)])
        (ar.move D "x25") ["I64" D])
  "bytes_concat" X Y D -> (ar.concat X Y D)
  Op X Y D ->
    (do (arm.lines [(make-string "cmp ~A, ~A" X Y) (make-string "cset ~A, ~A" D Op)]) ["Bool" D])
    where (element? Op ["eq" "lt" "le" "gt" "ge"]))

(define ar.prim
  "eq" [[T X] [T Y]] K ->
    (ar.call (if (= "_fenrir_entry" (value arm.*entry*)) "_fen_equal" "fen_equal")
             [[T X] [T Y]] "Bool" K false) where (mg.pointer? T)
  Op [[_ X] [_ Y]] K -> (ar.binary Op X Y (ar.new K)))

(define ar.materialize
  "int" S D -> (do (arm.line (make-string "mov ~A, #~A" D S)) ["I64" D])
              where (or (= S "-1") (rc.small-imm? S))
  "bool" B D -> (do (arm.line (make-string "mov ~A, #~A" D (if B 1 0))) ["Bool" D]))

(define ar.expr
  ["prim" _ "eq" ["prim" _ "sub" ["var" _ Q]
     ["prim" _ "mul" ["int" _ "2"] ["prim" _ "div" ["var" _ Q] ["int" _ "2"]]]] ["int" _ "1"]] Env K ->
    (let X (ar.reg (arm.lookup Q Env)) D (ar.new K)
      (do (arm.lines [(make-string "and x25, ~A, #0x8000000000000001" X)
                      "cmp x25, #1" (make-string "cset ~A, eq" D)]) ["Bool" D]))
  ["prim" _ Op A ["int" _ N]] Env K ->
    (let X (ar.expr A Env K)
      (ar.checked (if (= Op "add") "adds" "subs") (ar.reg X) (cn "#" N) (ar.new K)))
     where (and (element? Op ["add" "sub"]) (rc.small-imm? N))
  ["var" _ V] Env _ -> (arm.lookup V Env)
  ["int" _ N] _ K -> (ar.materialize "int" N (ar.new K))
  ["bool" _ B] _ K -> (ar.materialize "bool" B (ar.new K))
  ["bytes" Id Hex] _ K ->
    (let D (ar.new K)
      (do (mg.byte-literal Id Hex) (ar.address D (cn "Lbytes" Id)) ["Bytes" D]))
  ["prim" _ "not" E] Env K ->
    (let D (ar.new K) X (ar.expr E Env K)
      (do (arm.line (make-string "eor ~A, ~A, #1" D (ar.reg X))) ["Bool" D]))
  ["prim" _ "bytes_length" E] Env K ->
    (let D (ar.new K) X (ar.expr E Env K)
      (do (arm.line (make-string "ldr ~A, [~A, #8]" D (ar.reg X))) ["I64" D]))
  ["prim" _ Op A B] Env K -> (ar.prim Op (ar.actuals [A B] Env K) K)
  ["call" _ F Arg] Env K -> (ar.invoke F Arg Env K false)
  E Env K -> (ar.construct E Env K) where (= "construct" (hd E))
  E Env K ->
    (let D (ar.new K) Label (cn "LregionJoin" (mg.nth 1 E))
         T (ar.block E Env K [D Label])
       (do (arm.line (cn Label ":")) [T D])) where (element? (hd E) ["let" "match" "if"])
  E _ _ -> (error "unsupported expression ~A" (hd E)))

(define ar.finish
  [T R] tail -> (do (ar.move "x0" R) (arm.line "ret") T)
  [T R] [D Label] -> (do (ar.move D R) (arm.line (cn "b " Label)) T))

(define ar.bind
  [] [] _ _ _ Env _ -> Env
  [V | Vs] [T | Ts] X Offset Used Env K ->
    (if (element? V Used)
        (let D (ar.new [X | K])
          (do (arm.line (make-string "ldr ~A, [~A, #~A]" D X Offset))
              (ar.bind Vs Ts X (+ Offset 8) Used [[V [T D]] | Env] [D | K])))
        (ar.bind Vs Ts X (+ Offset 8) Used Env K)))

(define ar.arm
  [Name Vs Body] [T X] Env K Exit ->
    (let Used (pc.free Body)
         Rest (ar.keep (pc.diff Used Vs) Env K)
         Types (mg.nth 1 (mg.variant Name T))
         Inner (ar.bind Vs Types X 8 Used Env Rest)
      (ar.block Body Inner K Exit)))

(define ar.arms
  _ [Arm] Subject Env K Exit -> (ar.arm Arm Subject Env K Exit)
  Id [[Name Vs B] | Arms] [T X] Env K Exit ->
    (let Tag (hd (mg.variant Name T)) Next (make-string "LregionArm~Ax~A" Id Tag)
      (do (arm.lines [(make-string "cmp x25, #~A" Tag) (cn "b.ne " Next)])
          (ar.arm [Name Vs B] [T X] Env K Exit)
          (arm.line (cn Next ":"))
          (ar.arms Id Arms [T X] Env K Exit))))

(define ar.branch
  ["prim" _ "eq" X ["int" _ "0"]] Env K Label ->
    (let V (ar.expr X Env K)
      (arm.line (make-string "cbnz ~A, ~A" (ar.reg V) Label)))
  ["prim" _ Op A ["int" _ N]] Env K Label ->
    (let V (ar.expr A Env K)
      (arm.lines [(make-string "cmp ~A, #~A" (ar.reg V) N) (cn (rc.inv-cond Op) Label)]))
    where (and (element? Op ["eq" "lt" "le" "gt" "ge"]) (rc.small-imm? N))
  ["prim" _ Op A B] Env K Label ->
    (let Ss (ar.actuals [A B] Env K)
      (if (mg.pointer? (hd (hd Ss)))
          (let V (ar.prim Op Ss K)
            (arm.line (make-string "cbz ~A, ~A" (ar.reg V) Label)))
          (arm.lines [(make-string "cmp ~A, ~A" (ar.reg (hd Ss)) (ar.reg (hd (tl Ss))))
                      (cn (rc.inv-cond Op) Label)])))
    where (element? Op ["eq" "lt" "le" "gt" "ge"])
  E Env K Label ->
    (let V (ar.expr E Env K)
      (arm.line (make-string "cbz ~A, ~A" (ar.reg V) Label))))

(define ar.block
  ["let" _ V E B] Env K Exit ->
    (let R (ar.expr E Env (ar.keep (pc.remove V (pc.free B)) Env K))
      (ar.block B [[V R] | Env] K Exit))
  ["if" Id C Y N] Env K Exit ->
    (let Next (cn "LregionElse" Id)
      (do (ar.branch C Env (ar.keep (pc.union (pc.free Y) (pc.free N)) Env K) Next)
          (ar.block Y Env K Exit)
          (arm.line (cn Next ":"))
          (ar.block N Env K Exit)))
  ["match" Id E | Arms] Env K Exit ->
    (let P (ar.expr E Env (ar.keep (pc.free-arms Arms) Env K))
       (do (arm.line (make-string "ldrh w25, [~A, #4]" (ar.reg P)))
           (ar.arms Id Arms P Env K Exit)))
  ["call" _ F Arg] Env _ tail -> (ar.invoke F Arg Env [] true)
  E Env K Exit -> (ar.finish (ar.expr E Env K) Exit))

(define ar.params
  [] _ -> []
  [[V T] | Ps] I -> [[V [T (make-string "x~A" I)]] | (ar.params Ps (+ I 1))])

(define ar.fn
  F -> (let Shape (arm.lookup (arm.field "name" F) (value mg.*shapes*))
            Body (if (= none Shape) (arm.field "body" F) (mg.nth 1 Shape))
            Env (if (= none Shape) [[(arm.field "parameter_id" F) [(arm.field "argument_type" F) "x0"]]]
                    (ar.params (hd Shape) 0))
         (do (if (= (arm.field "effects" F) []) skip (error "effectful function"))
             (arm.line (make-string "LregionFn~A:" (arm.field "id" F)))
             (ar.block Body Env [] tail))))

(define ar.bytes
  [Id Hex] ->
    (let N (/ (buffer.length (buffer.from-string Hex)) 2)
      (do (if (> N 56) (error "long byte literal") skip)
          (arm.lines [".p2align 3" (cn (cn "Lbytes" Id) ":")
                      ".long 0" ".short 65533" ".byte 0,11" (make-string ".quad ~A" N)])
          (mg.byte-data Hex)
          (if (< N 56) (arm.line (make-string ".zero ~A" (- 56 N))) skip))))

(define ar.wrapper
  Id -> (let Saves ["x19" "x20" "x21" "x22" "x23" "x24" "x25" "x26" "x27" "x28" "x0" "x30"]
          (do (ar.save Saves)
              (arm.lines ["mov x28, sp" "sub sp, sp, #3840" "mov x27, sp"
                          "sub x24, x28, #3, lsl #12" (cn "bl LregionFn" Id)
                          "mov sp, x28" "mov x1, #0"])
              (ar.restore (subst "xzr" "x0" Saves))
              (arm.lines ["ret" "LregionExit:" "mov sp, x28"])
              (ar.restore Saves)
              (arm.line "b LregionOrdinary"))))

(define ar.compile
  A Target ->
    (let Fs (arm.field "functions" A)
         Fns (set mg.*functions* (map (/. F [(arm.field "name" F) F]) Fs))
         Ds (set mg.*types* (mg.type-table (arm.field "datatypes" A) 7))
         Shapes (set mg.*shapes* (map (/. F [(arm.field "name" F) (mg.unpacked (arm.field "argument_type" F) F)]) Fs))
         Entry (arm.lookup (arm.field "entry" A) Fns)
         Setup (set arm.*entry* Target) Mem (set arm.*memory* "rc")
         Images (set mg.*images* []) Literals (set mg.*bytes* [])
      (do (if (and (= "I64" (arm.field "argument_type" Entry)) (= "I64" (arm.field "result_type" Entry)))
              skip (error "scalar boundary required"))
          (ar.wrapper (arm.field "id" Entry))
          (map (function ar.fn) Fs)
          (map (function ar.bytes) (value mg.*bytes*))
          (map (function mg.image-data) (value mg.*images*)))))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 4 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Plans (json.parse (read-file-as-string (nth 7 Args)) [])
     Bits (set ar.*bits* (map (/. P [(arm.field "id" P) (arm.field "kind" P)]) Plans))
     Out (set arm.*out* (open (nth 5 Args) out))
     Init (set arm.*buffer* none)
  (do (ar.compile A (nth 6 Args)) (close Out)))
