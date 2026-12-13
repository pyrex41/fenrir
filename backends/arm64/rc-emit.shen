\\ Perceus RC + Borrow Inference + Generic Hot-Path ARM64 emitter.
\\ Active when FENRIR_MEMORY=rc. Produces zero-GC ARM64 code with:
\\ - Zero fen_enter / fen_leave_result shadow-stack root frames (on non-task code)
\\ - Perceus borrow inference for read-only Ldirect pointer parameters
\\ - Callee-saved register allocation (x21..x28) for scalars and borrowed pointers
\\ - Inline ARM64 dup/drop/split fast paths (skipping rc==0 static literals)
\\ - Hollow reuse tokens (fen_split_reuse / fen_split_drop) preserving rc==1 on children
\\ - Entry-hoisted rc==1 fast loops (FLbody) with branchless in-place reuse
\\ - Compact literals, immediate add/sub, positive-divisor sdiv, fused if-branches
\\ - Zero-leak trap/discontinue unwind via Lunwind -> fen_drop_frame

(define rc.reg-name
  0 -> "x21" 1 -> "x22" 2 -> "x23" 3 -> "x24"
  4 -> "x25" 5 -> "x26" 6 -> "x27" 7 -> "x28")

(define rc.slot-owned?
  [_ oreg _] -> true
  [_ reg _] -> false
  [_ word _] -> false
  [Type _] -> (mg.pointer? Type))

(define rc.slot-scalar
  T -> (let R (value rc.*regs*)
            OP (value rc.*oreg-peak*)
         (if (< (+ R OP) 8)
             (do (set rc.*regs* (+ R 1))
                 (if (> (+ R 1) (value rc.*reg-peak*)) (set rc.*reg-peak* (+ R 1)) skip)
                 [T reg (rc.reg-name R)])
             (let I (value mg.*words*)
                  N (+ I 1)
               (do (set mg.*words* N)
                   (if (> N (value mg.*word-peak*)) (set mg.*word-peak* N) skip)
                   [T word I])))))

(define rc.slot
  T -> (if (mg.pointer? T)
           (let O (value rc.*oregs*)
                RP (value rc.*reg-peak*)
             (if (and (not (value mg.*tasks*))
                      (< (+ O RP) 8))
                 (let Idx (- 7 O)
                      Reg (rc.reg-name Idx)
                   (do (set rc.*oregs* (+ O 1))
                       (if (> (+ O 1) (value rc.*oreg-peak*)) (set rc.*oreg-peak* (+ O 1)) skip)
                       [T oreg Reg]))
                 (mg.slot T)))
           (rc.slot-scalar T)))

(define rc.access
  "ldr" Reg [_ oreg R] -> (if (= Reg R) skip (arm.line (make-string "mov ~A, ~A" Reg R)))
  "str" Reg [_ oreg R] -> (if (= Reg R) skip (arm.line (make-string "mov ~A, ~A" R Reg)))
  "ldr" Reg [_ reg R] -> (if (= Reg R) skip (arm.line (make-string "mov ~A, ~A" Reg R)))
  "str" Reg [_ reg R] -> (if (= Reg R) skip (arm.line (make-string "mov ~A, ~A" R Reg)))
  Op Reg [_ word I] -> (arm.line (make-string "~A ~A, [x20, #~A]" Op Reg (* 8 I)))
  Op Reg [Type I] -> (mg.access Op Reg [Type I]))

(define rc.save
  T -> (let S (rc.slot T) Written (rc.access "str" "x0" S) S))

(define rc.clear-fast
  0 _ -> done
  1 Off -> (arm.line (make-string "str xzr, [x19, #~A]" Off))
  N Off -> (do (arm.line (make-string "stp xzr, xzr, [x19, #~A]" Off))
               (rc.clear-fast (- N 2) (+ Off 16))) where (<= N 12)
  N _ -> (mg.clear N))

(define rc.lbl
  Prefix Id -> (cn (value rc.*prefix*) (cn Prefix Id)))

(define rc.literal-words
  [W0 W1 W2 W3] ->
    (do (arm.line (make-string "movz x0, #~A" W0))
        (if (= W1 0) skip (arm.line (make-string "movk x0, #~A, lsl #16" W1)))
        (if (= W2 0) skip (arm.line (make-string "movk x0, #~A, lsl #32" W2)))
        (if (= W3 0) skip (arm.line (make-string "movk x0, #~A, lsl #48" W3)))))

(define rc.small-imm?
  S -> (and (<= (buffer.length (buffer.from-string S)) 4)
            (and (not (= "-" (pos S 0))) (<= (mg.index S 0) 4095))))

(define rc.pos-u16?
  S -> (and (<= (buffer.length (buffer.from-string S)) 5)
            (and (not (= "-" (pos S 0)))
                 (let N (mg.index S 0) (and (> N 0) (<= N 65535))))))

(define rc.pos-i31?
  S -> (and (<= (buffer.length (buffer.from-string S)) 10)
            (and (not (= "-" (pos S 0)))
                 (let N (mg.index S 0) (and (> N 0) (<= N 2147483647))))))

(define rc.pow2-log-iter
  D P K -> K where (= D P)
  D P _ -> -1 where (> P D)
  D P K -> (rc.pow2-log-iter D (* P 2) (+ K 1)))

(define rc.log2-floor-iter
  D P K -> K where (> (* P 2) D)
  D P K -> (rc.log2-floor-iter D (* P 2) (+ K 1)))

(define rc.limbs-shl1
  [] Carry -> []
  [W | Ws] Carry ->
    (let V (+ (* W 2) Carry)
      (if (>= V 65536) [(- V 65536) | (rc.limbs-shl1 Ws 1)]
          [V | (rc.limbs-shl1 Ws 0)])))

(define rc.limbs-add1
  [] _ -> []
  [W | Ws] 0 -> [W | Ws]
  [W | Ws] 1 ->
    (let V (+ W 1)
      (if (>= V 65536) [(- V 65536) | (rc.limbs-add1 Ws 1)]
          [V | Ws])))

\\ Compute 4x16-bit limbs of floor(2^Steps / D) + 1 by binary long division.
(define rc.magic-div-loop
  0 _ _ Limbs -> (rc.limbs-add1 Limbs 1)
  Steps D Rem Limbs ->
    (let R2 (* Rem 2)
      (if (>= R2 D)
          (rc.magic-div-loop (- Steps 1) D (- R2 D) (rc.limbs-shl1 Limbs 1))
          (rc.magic-div-loop (- Steps 1) D R2 (rc.limbs-shl1 Limbs 0)))))

(define rc.emit-const-div
  1 -> (arm.line "mov x0, x1")
  D ->
    (let K (rc.pow2-log-iter D 1 0)
      (if (> K 0)
          (arm.lines ["asr x2, x1, #63"
                      (make-string "add x0, x1, x2, lsr #~A" (- 64 K))
                      (make-string "asr x0, x0, #~A" K)])
          (let S (rc.log2-floor-iter D 1 0)
               Limbs (rc.magic-div-loop (+ 64 S) D 1 [0 0 0 0])
               W3 (mg.nth 3 Limbs)
            (do (rc.literal-words Limbs)
                (arm.line "smulh x0, x1, x0")
                (if (>= W3 32768) (arm.line "add x0, x0, x1") skip)
                (if (> S 0) (arm.line (make-string "asr x0, x0, #~A" S)) skip)
                (arm.line "sub x0, x0, x1, asr #63"))))))

(define rc.enabled?
  -> (= (value arm.*memory*) "rc"))

(define rc.heap-addr
  Reg -> (if (= (value arm.*entry*) "_fenrir_entry")
             (arm.lines [(make-string "adrp ~A, _fen_managed_heap@PAGE" Reg)
                         (make-string "add ~A, ~A, _fen_managed_heap@PAGEOFF" Reg Reg)])
             (arm.lines [(make-string "adrp ~A, fen_managed_heap" Reg)
                         (make-string "add ~A, ~A, :lo12:fen_managed_heap" Reg Reg)])))

(define rc.alloc-inline
  Id Mask Tag Arity ->
    (let SC (pc.size-class Arity)
         FlOff (* 8 SC)
         Bytes (pc.size-class-bytes SC)
         Flags (+ SC 4)
      (do (rc.heap-addr "x3")
          (arm.lines [(make-string "ldr x0, [x3, #~A]" FlOff)
                      "cbz x0, 1f"
                      "ldr x4, [x0, #0]"
                      (make-string "str x4, [x3, #~A]" FlOff)
                      "b 2f"
                      "1:"
                      "ldr x0, [x3, #32]"
                      "ldr x4, [x3, #40]"
                      (make-string "add x5, x0, #~A" Bytes)
                      "cmp x5, x4"
                      "b.ls 4f"])
          (arm.trap 3 Id)
          (arm.lines ["4:"
                      "str x5, [x3, #32]"
                      "2:"
                      "ldr x4, [x3, #48]"
                      "add x4, x4, #1"
                      "str x4, [x3, #48]"
                      "mov w4, #1"
                      "str w4, [x0, #0]"
                      (make-string "mov w4, #~A" Tag)
                      "strh w4, [x0, #4]"
                      (make-string "mov w4, #~A" (+ Mask (* 256 Flags)))
                      "strh w4, [x0, #6]"]))))

(define rc.dup-x0
  -> (arm.lines ["cbz x0, 9f" "ldr w2, [x0, #0]" "cbz w2, 9f"
                 "add w2, w2, #1" "str w2, [x0, #0]" "9:"]))

(define rc.drop-x0
  -> (do (arm.lines ["cbz x0, 9f" "ldr w2, [x0, #0]" "cbz w2, 9f"
                     "subs w2, w2, #1" "str w2, [x0, #0]" "b.ne 9f"
                     "ldrb w2, [x0, #6]" "cbnz w2, 8f"])
         (rc.heap-addr "x3")
         (arm.lines ["ldr x2, [x3, #56]" "cbnz x2, 8f"
                     "ldr x2, [x3, #48]" "sub x2, x2, #1" "str x2, [x3, #48]"
                     "ldrb w4, [x0, #7]"
                     "and w4, w4, #3"
                     "add x3, x3, x4, lsl #3"
                     "ldr x2, [x3, #0]" "str x2, [x0, #0]" "str x0, [x3, #0]"
                     "b 9f" "8:"])
         (mg.runtime "drop_slow")
         (arm.line "9:")))

(define rc.clear-slot
  [_ oreg R] -> (arm.line (make-string "mov ~A, xzr" R))
  [_ reg _] -> skip
  [_ word _] -> skip
  [Type I] -> (if (mg.pointer? Type)
                  (arm.line (make-string "str xzr, [x19, #~A]" (* 8 I)))
                  skip))

(define rc.consume-slot
  Reg S -> (do (rc.access "ldr" Reg S) (rc.clear-slot S)))

(define rc.drop-slot
  [_ oreg R] -> (do (arm.lines [(make-string "mov x0, ~A" R) (make-string "mov ~A, xzr" R)])
                    (rc.drop-x0))
  [_ reg _] -> skip
  [_ word _] -> skip
  [Type I] -> (if (mg.pointer? Type)
                  (do (arm.line (make-string "ldr x0, [x19, #~A]" (* 8 I)))
                      (arm.line (make-string "str xzr, [x19, #~A]" (* 8 I)))
                      (rc.drop-x0))
                  skip))

(define rc.reg-idx
  "x21" -> 0 "x22" -> 1 "x23" -> 2 "x24" -> 3
  "x25" -> 4 "x26" -> 5 "x27" -> 6 "x28" -> 7)

(define rc.slot-id
  [_ oreg R] -> (+ 1000 (rc.reg-idx R))
  [_ I] -> I where (number? I)
  _ -> -1)

(define rc.live-slot-ids
  [] _ _ -> []
  [[V S] | Rest] LiveVars Seen ->
    (if (element? V Seen)
        (rc.live-slot-ids Rest LiveVars Seen)
        (let Id (rc.slot-id S)
          (if (and (element? V LiveVars) (>= Id 0))
              [Id | (rc.live-slot-ids Rest LiveVars [V | Seen])]
              (rc.live-slot-ids Rest LiveVars [V | Seen])))))

\\ Drop every owned pointer variable in Env whose slot is NOT live in KeepVars.
(define rc.drop-env-not-in
  Env KeepVars Seen ->
    (rc.drop-env-not-in-slots Env (rc.live-slot-ids Env KeepVars []) Seen []))

(define rc.drop-env-not-in-slots
  [] _ _ _ -> done
  [[V S] | Rest] KeepIds Seen SeenIds ->
    (if (element? V Seen)
        (rc.drop-env-not-in-slots Rest KeepIds Seen SeenIds)
        (let Id (rc.slot-id S)
          (if (or (not (rc.slot-owned? S)) (or (element? Id KeepIds) (element? Id SeenIds)))
              (rc.drop-env-not-in-slots Rest KeepIds [V | Seen] SeenIds)
              (do (rc.drop-slot S)
                  (rc.drop-env-not-in-slots Rest KeepIds [V | Seen] [Id | SeenIds]))))))

\\ Drop owned pointer variables in Env that are in WasLive but whose slot is NOT live in NowLive.
(define rc.drop-branch-dead
  Env WasLive NowLive Seen ->
    (rc.drop-branch-dead-slots Env WasLive (rc.live-slot-ids Env NowLive []) Seen []))

(define rc.drop-branch-dead-slots
  [] _ _ _ _ -> done
  [[V S] | Rest] WasLive KeepIds Seen SeenIds ->
    (if (element? V Seen)
        (rc.drop-branch-dead-slots Rest WasLive KeepIds Seen SeenIds)
        (let Id (rc.slot-id S)
          (if (and (rc.slot-owned? S)
                   (and (element? V WasLive)
                        (and (not (element? Id KeepIds)) (not (element? Id SeenIds)))))
              (do (rc.drop-slot S)
                  (rc.drop-branch-dead-slots Rest WasLive KeepIds [V | Seen] [Id | SeenIds]))
              (rc.drop-branch-dead-slots Rest WasLive KeepIds [V | Seen] SeenIds)))))

\\ Transfer ownership of Slots into fields [I..] of object in x0, clearing each owned slot.
(define rc.move-fields
  [] _ -> done
  [S | Ss] I -> (do (rc.consume-slot "x2" S)
                    (arm.line (make-string "str x2, [x0, #~A]" (+ 8 (* 8 I))))
                    (rc.move-fields Ss (+ I 1))))

\\ Zero unused fields [I..Limit-1] of an allocated/reused object in x0 so fen_equal stays exact.
(define rc.zero-tail-fields-to
  I Limit -> done where (>= I Limit)
  I Limit -> (do (arm.line (make-string "str xzr, [x0, #~A]" (+ 8 (* 8 I))))
                 (rc.zero-tail-fields-to (+ I 1) Limit)))

(define rc.zero-tail-fields
  I -> (rc.zero-tail-fields-to I (pc.size-class-fields (pc.size-class I))))

(define rc.mask
  [] -> 0
  [[T | _] | Ss] -> (+ (if (mg.pointer? T) 1 0) (* 2 (rc.mask Ss))))

(define rc.aggregate
  _ Tag T [] -> (do (if (element? Tag (value mg.*constants*)) skip
                        (set mg.*constants* [Tag | (value mg.*constants*)]))
                    (mg.address (make-string "Lnullary~A" Tag)) (rc.save T))
  Id Tag T Slots ->
    (do (if (> (length Slots) 8) (error "native object exceeds eight fields") skip)
        (rc.alloc-inline Id (rc.mask Slots) Tag (length Slots))
        (rc.zero-tail-fields (length Slots)) (rc.move-fields Slots 0) (rc.save T)))

(define rc.construct-reuse
  Id TokVar T Tag Slots Env ->
    (let TokSlot (arm.lookup TokVar Env)
         KnownNonNull (element? TokVar (value rc.*nonnull-toks*))
         Mask (rc.mask Slots)
         LReuse (rc.lbl "Lreuse" Id)
         LFill (rc.lbl "Lfill" Id)
      (do (if (> (length Slots) 8) (error "native object exceeds eight fields") skip)
          (rc.consume-slot "x4" TokSlot)
          (if KnownNonNull
              (arm.lines ["mov x0, x4"
                          (make-string "mov w1, #~A" Tag)
                          "strh w1, [x0, #4]"
                          (make-string "mov w2, #~A" Mask)
                          "strb w2, [x0, #6]"])
              (do (arm.line (cn "cbnz x4, " LReuse))
                  (rc.alloc-inline Id Mask Tag (length Slots))
                  (arm.lines [(cn "b " LFill)
                              (cn LReuse ":")
                              "mov x0, x4"
                              (make-string "mov w1, #~A" Tag)
                              "strh w1, [x0, #4]"
                              (make-string "mov w2, #~A" Mask)
                              "strb w2, [x0, #6]"])))
          (if KnownNonNull skip (arm.line (cn LFill ":")))
          (rc.zero-tail-fields (length Slots))
          (rc.move-fields Slots 0)
          (rc.save T))))

(define rc.eval-list
  [] _ _ -> []
  [E | Es] Env Live ->
    (let After (pc.union (pc.free-list Es) Live)
         S (rc.expr E Env After)
      [S | (rc.eval-list Es Env Live)]))

\\ Release temporary slots (x19, x20, x21..x28) allocated inside a subexpression,
\\ moving only the escaped result into a fresh slot below the released range.
(define rc.slot-escaped?
  [_ oreg R] _ _ _ ORegs -> (>= (- 7 (rc.reg-index R)) ORegs)
  [_ reg R] _ _ Regs _ -> (>= (rc.reg-index R) Regs)
  [_ word I] _ Words _ _ -> (>= I Words)
  [Type I] Roots Words _ _ -> (>= I (if (mg.pointer? Type) Roots Words)))

(define rc.reg-index
  "x21" -> 0 "x22" -> 1 "x23" -> 2 "x24" -> 3
  "x25" -> 4 "x26" -> 5 "x27" -> 6 "x28" -> 7)

(define rc.expr
  E Env Live ->
    (let Roots (value mg.*roots*) Words (value mg.*words*) Regs (value rc.*regs*) ORegs (value rc.*oregs*)
         S (rc.expression E Env Live)
         R (set mg.*roots* Roots) W (set mg.*words* Words) G (set rc.*regs* Regs) O (set rc.*oregs* ORegs)
      (if (rc.slot-escaped? S Roots Words Regs ORegs)
          (let Out (rc.slot (hd S))
            (do (if (= S Out) skip
                    (do (rc.consume-slot "x0" S) (rc.access "str" "x0" Out)))
                Out))
          S)))

\\ Bind only used fields of scrutinee S (in x2) into arm slots, without duping yet.
(define rc.load-arm-fields-loop
  [] [] _ _ Env -> Env
  [V | Vs] [T | Ts] I Body Env ->
    (if (pc.live? V Body)
        (do (arm.line (make-string "ldr x0, [x2, #~A]" (+ 8 (* 8 I))))
            (rc.load-arm-fields-loop Vs Ts (+ I 1) Body [[V (rc.save T)] | Env]))
        (rc.load-arm-fields-loop Vs Ts (+ I 1) Body Env)))

(define rc.load-arm-fields
  [] [] _ _ _ Env -> Env
  Vs Ts S I Body Env ->
    (do (rc.access "ldr" "x2" S)
        (rc.load-arm-fields-loop Vs Ts I Body Env)))

(define rc.dup-arm-fields
  [] [] _ _ -> done
  [V | Vs] [T | Ts] Body Scope ->
    (do (if (and (mg.pointer? T) (pc.live? V Body))
            (do (rc.access "ldr" "x0" (arm.lookup V Scope)) (rc.dup-x0))
            skip)
        (rc.dup-arm-fields Vs Ts Body Scope)))

(define rc.all-ptr-mask
  [] _ -> 0
  [T | Ts] I -> (+ (if (mg.pointer? T) (pc.pow2 I) 0) (rc.all-ptr-mask Ts (+ I 1))))

(define rc.load-arm-fields-borrow-loop
  [] _ _ _ Env -> Env
  [V | Vs] [T | Ts] I Body Env ->
    (if (pc.live? V Body)
        (do (arm.line (make-string "ldr x0, [x2, #~A]" (+ 8 (* 8 I))))
            (let Slot (rc.slot-scalar T)
                 W (rc.access "str" "x0" Slot)
              (rc.load-arm-fields-borrow-loop Vs Ts (+ I 1) Body [[V Slot] | Env])))
        (rc.load-arm-fields-borrow-loop Vs Ts (+ I 1) Body Env)))

(define rc.load-arm-fields-borrow
  [] _ _ _ _ Env -> Env
  Vs Ts S I Body Env ->
    (do (rc.access "ldr" "x2" S)
        (rc.load-arm-fields-borrow-loop Vs Ts I Body Env)))

(define rc.arm-consume
  reuse TokVar S Vs Ts Body Scope KnownUnique ->
    (let UsedMask (pc.used-field-mask Vs Ts Body 0)
         AllPtrMask (rc.all-ptr-mask Ts 0)
         UnusedMask (- AllPtrMask UsedMask)
      (if (and KnownUnique (= UnusedMask 0))
          (do (rc.consume-slot "x0" S)
              (arm.line "strb wzr, [x0, #6]")
              (set rc.*nonnull-toks* [TokVar | (value rc.*nonnull-toks*)])
              [[TokVar (rc.save ["Tuple"])] | Scope])
          (if (= UnusedMask 0)
              (do (rc.consume-slot "x0" S)
                  (arm.lines ["ldr w2, [x0, #0]" "cmp w2, #1" "b.ne 8f"
                              "strb wzr, [x0, #6]" "b 9f" "8:"
                              "cbz w2, 7f" (make-string "mov x1, #~A" UsedMask)])
                  (mg.runtime "split_reuse")
                  (arm.lines ["b 9f" "7:" "mov x0, #0" "9:"])
                  [[TokVar (rc.save ["Tuple"])] | Scope])
              (do (rc.consume-slot "x0" S)
                  (arm.lines ["ldr w2, [x0, #0]" "cbz w2, 7f"
                              (make-string "mov x1, #~A" UsedMask)])
                  (mg.runtime "split_reuse")
                  (arm.lines ["b 9f" "7:" "mov x0, #0" "9:"])
                  [[TokVar (rc.save ["Tuple"])] | Scope]))))
  drop _ S Vs Ts Body Scope _ ->
    (let UsedMask (pc.used-field-mask Vs Ts Body 0)
         AllPtrMask (rc.all-ptr-mask Ts 0)
         UnusedMask (- AllPtrMask UsedMask)
      (if (= UsedMask 0)
          (do (rc.consume-slot "x0" S) (rc.drop-x0) Scope)
          (if (= UnusedMask 0)
              (do (rc.consume-slot "x0" S)
                  (arm.lines ["ldr w2, [x0, #0]" "cbz w2, 9f" "cmp w2, #1" "b.ne 8f"])
                  (rc.heap-addr "x3")
                  (arm.lines ["ldr x2, [x3, #56]" "cbnz x2, 8f"
                              "ldr x2, [x3, #48]" "sub x2, x2, #1" "str x2, [x3, #48]"
                              "ldrb w4, [x0, #7]" "and w4, w4, #3"
                              "add x3, x3, x4, lsl #3"
                              "ldr x2, [x3, #0]" "str x2, [x0, #0]" "str x0, [x3, #0]"
                              "b 9f" "8:"
                              (make-string "mov x1, #~A" UsedMask)])
                  (mg.runtime "split_drop")
                  (arm.line "9:")
                  Scope)
              (do (rc.consume-slot "x0" S)
                  (arm.lines ["ldr w2, [x0, #0]" "cbz w2, 9f"
                              (make-string "mov x1, #~A" UsedMask)])
                  (mg.runtime "split_drop")
                  (arm.line "9:")
                  Scope))))
  borrow _ _ _ _ _ Scope _ -> Scope
  keep _ _ Vs Ts Body Scope _ ->
    (do (rc.dup-arm-fields Vs Ts Body Scope) Scope))

(define rc.dispatch
  [] _ _ -> (arm.line "brk #0")
  [[Name | _] | Arms] Type Id ->
    (let Tag (hd (mg.variant Name Type))
      (do (arm.lines [(make-string "mov x2, #~A" Tag) "cmp x0, x2"
                      (make-string "b.eq ~Ax~A" (rc.lbl "Lmatch" Id) Tag)])
          (rc.dispatch Arms Type Id))))

(define rc.arms
  [] _ _ _ _ _ _ _ Result -> Result
  [[Name Vs Body Mode TokVar] | Arms] S SubjectVar KnownUnique Id Env AllArmsLive Live Result ->
    (let SaveR (value mg.*roots*) SaveW (value mg.*words*) SaveG (value rc.*regs*) SaveO (value rc.*oregs*)
         C (mg.variant Name (hd S))
         Ts (hd (tl C))
         Label (arm.line (make-string "~Ax~A:" (rc.lbl "Lmatch" Id) (hd C)))
         ArmFree (pc.union (pc.diff (pc.free Body) Vs) Live)
         SaveNonNull (value rc.*nonnull-toks*)
         Scope0 (if (= Mode borrow)
                    (rc.load-arm-fields-borrow Vs Ts S 0 Body Env)
                    (rc.load-arm-fields Vs Ts S 0 Body Env))
         Scope1 (rc.arm-consume Mode TokVar S Vs Ts Body Scope0 KnownUnique)
         DeadDrop (rc.drop-branch-dead Env (pc.remove SubjectVar AllArmsLive) (pc.remove SubjectVar ArmFree) [])
         Value (rc.expr Body Scope1 Live)
         RestoreNN (set rc.*nonnull-toks* SaveNonNull)
         ResetR (set mg.*roots* SaveR)
         ResetW (set mg.*words* SaveW)
         ResetG (set rc.*regs* SaveG)
         ResetO (set rc.*oregs* SaveO)
         Out (if (= Result none) (rc.slot (hd Value)) Result)
      (do (rc.consume-slot "x0" Value) (rc.access "str" "x0" Out)
          (arm.line (cn "b " (rc.lbl "Lmatched" Id)))
          (rc.arms Arms S SubjectVar KnownUnique Id Env AllArmsLive Live Out))))

(define rc.tail-arms
  [] _ _ _ _ _ _ _ -> done
  [[Name Vs Body Mode TokVar] | Arms] S SubjectVar KnownUnique Id Env AllArmsLive Live ->
    (let SaveR (value mg.*roots*) SaveW (value mg.*words*) SaveG (value rc.*regs*) SaveO (value rc.*oregs*)
         C (mg.variant Name (hd S))
         Ts (hd (tl C))
         Label (arm.line (make-string "~Ax~A:" (rc.lbl "Lmatch" Id) (hd C)))
         ArmFree (pc.union (pc.diff (pc.free Body) Vs) Live)
         SaveNonNull (value rc.*nonnull-toks*)
         Scope0 (if (= Mode borrow)
                    (rc.load-arm-fields-borrow Vs Ts S 0 Body Env)
                    (rc.load-arm-fields Vs Ts S 0 Body Env))
         Scope1 (rc.arm-consume Mode TokVar S Vs Ts Body Scope0 KnownUnique)
         DeadDrop (rc.drop-branch-dead Env (pc.remove SubjectVar AllArmsLive) (pc.remove SubjectVar ArmFree) [])
         Done (rc.tail Body Scope1 Live)
         RestoreNN (set rc.*nonnull-toks* SaveNonNull)
         ResetR (set mg.*roots* SaveR)
         ResetW (set mg.*words* SaveW)
         ResetG (set rc.*regs* SaveG)
         ResetO (set rc.*oregs* SaveO)
      (rc.tail-arms Arms S SubjectVar KnownUnique Id Env AllArmsLive Live)))

(define rc.var
  V Env Live ->
    (let S (arm.lookup V Env)
      (if (and (mg.pointer? (hd S)) (or (not (rc.slot-owned? S)) (element? V Live)))
          (do (rc.access "ldr" "x0" S) (rc.dup-x0) (rc.save (hd S)))
          S)))

(define rc.lambda
  Id Param Arg Result Effects Body Env Live ->
    (let Captures (mg.captures Env Body)
         Slots (rc.eval-captures Captures Live)
         Fields (map (/. C [(hd C) (hd (hd (tl C)))]) Captures)
         F [object ["parameter_id" Param] ["argument_type" Arg] ["body" Body] ["id" Id] ["name" Id]]
         Label (cn "Llambda" Id)
      (do (if (> (length Slots) (mg.limit "max_inline_captures"))
              (mg.reject Id (make-string "Closure captures ~A bindings, exceeding the limit of ~A"
                             (length Slots) (mg.limit "max_inline_captures"))) skip)
          (if (rc.lambda-queued? Label (value mg.*lambdas*)) skip
              (set mg.*lambdas* [[F Fields Label] | (value mg.*lambdas*)]))
          (arm.lines [(make-string "mov x0, #~A" (* 2 (rc.mask Slots))) "mov x1, #0"])
          (mg.runtime "allocate_full") (arm.line "cbnz x0, 3f") (arm.trap 3 Id)
          (arm.lines ["3:" "mov x4, x0"]) (mg.address Label) (arm.lines ["str x0, [x4, #8]" "mov x0, x4"])
          (rc.zero-tail-fields (+ 1 (length Slots)))
          (rc.move-fields Slots 1) (rc.save ["Arrow" Arg Result Effects]))))

(define rc.lambda-queued?
  _ [] -> false
  Label [[_ _ Label] | _] -> true
  Label [_ | Rest] -> (rc.lambda-queued? Label Rest))

(define rc.eval-captures
  [] _ -> []
  [[V S] | Rest] Live ->
    (let Out (if (and (mg.pointer? (hd S)) (or (not (rc.slot-owned? S)) (element? V Live)))
                 (do (rc.access "ldr" "x0" S) (rc.dup-x0) (rc.save (hd S)))
                 S)
      [Out | (rc.eval-captures Rest Live)]))

\\ Evaluate direct-call arguments honoring borrowed parameter flags.
\\ Returns [Slots PostDrops] where PostDrops are owned slots that were passed
\\ borrowed (without dup) and must be dropped after a non-tail call returns.
(define rc.eval-direct-args
  [] _ _ _ _ -> [[] []]
  [E | Es] [true | Flags] Env Live IsSelfTail ->
    (let After (pc.union (pc.free-list Es) Live)
      (if (and (= (hd E) "var") (let S (arm.lookup (mg.nth 2 E) Env) (not (rc.slot-owned? S))))
          \\ Already borrowed in caller -> zero dup, zero drop!
          (let V (mg.nth 2 E) S (arm.lookup V Env)
               Rest (rc.eval-direct-args Es Flags Env (pc.union [V] Live) IsSelfTail)
            [[[S borrow] | (hd Rest)] (hd (tl Rest))])
          (if (and (= (hd E) "var") (and (not IsSelfTail) (element? (mg.nth 2 E) After)))
              \\ Owned in caller and still live -> pass borrowed directly; keep V live for sibling args!
              (let V (mg.nth 2 E) S (arm.lookup V Env)
                   Rest (rc.eval-direct-args Es Flags Env (pc.union [V] Live) IsSelfTail)
                   Drops (if (element? V Live) (hd (tl Rest)) [S | (hd (tl Rest))])
                [[[S borrow] | (hd Rest)] Drops])
              \\ Fresh temp or last-use owned var -> evaluate, pass borrowed, drop after call
              (let S (rc.expr E Env After)
                   Rest (rc.eval-direct-args Es Flags Env Live IsSelfTail)
                [[[S borrow] | (hd Rest)] [S | (hd (tl Rest))]]))))
  [E | Es] [_ | Flags] Env Live IsSelfTail ->
    (let After (pc.union (pc.free-list Es) Live)
         S (rc.expr E Env After)
         Rest (rc.eval-direct-args Es Flags Env Live IsSelfTail)
      [[[S own] | (hd Rest)] (hd (tl Rest))]))

(define rc.load-direct-args
  [] _ -> done
  [[S borrow] | Rest] I -> (do (rc.access "ldr" (make-string "x~A" (+ I 8)) S)
                               (rc.load-direct-args Rest (+ I 1)))
  [[S own] | Rest] I -> (do (rc.consume-slot (make-string "x~A" (+ I 8)) S)
                            (rc.load-direct-args Rest (+ I 1))))

(define rc.direct-call
  Name Es Env Live Tail ->
    (let F (arm.lookup Name (value mg.*functions*))
         Label (cn "Ldirect" (arm.field "id" F))
         Flags (pc.borrow-entry Name (value pc.*borrows*))
         IsSelf (and Tail (= Name (value mg.*self*)))
         Evald (rc.eval-direct-args Es Flags Env Live IsSelf)
         ArgPairs (hd Evald)
         PostDrops (hd (tl Evald))
         CanTail (and Tail (= PostDrops []))
      (if (and CanTail (= Name (value mg.*self*)))
          (do (set mg.*loops* true)
              (rc.load-direct-args ArgPairs 0)
              (arm.line (cn "b " (rc.lbl "Lrepeat" (arm.field "id" F)))))
          (do (rc.load-direct-args ArgPairs 0)
              (if CanTail
                  (do (rc.pop-frame) (arm.line (cn "b " Label)))
                  (do (arm.line (cn "bl " Label))
                      (arm.line (cn "cbnz x1, " (value mg.*unwind*)))
                      (if (= PostDrops []) skip
                          (if (and Tail (value rc.*unbox2*))
                              (do (arm.line "stp x0, x2, [sp, #-16]!")
                                  (rc.drop-list PostDrops)
                                  (arm.line "ldp x0, x2, [sp], #16"))
                              (do (arm.line "str x0, [sp, #-16]!")
                                  (rc.drop-list PostDrops)
                                  (arm.line "ldr x0, [sp], #16"))))
                      (if Tail
                          (do (arm.line "mov x1, #0") (arm.line (cn "b " (value mg.*return*))))
                          (rc.save (arm.field "result_type" F)))))))))

(define rc.direct-call-unbox2
  Name Es Env Live ->
    (let F (arm.lookup Name (value mg.*functions*))
         Label (cn "Ldirect" (arm.field "id" F))
         Flags (pc.borrow-entry Name (value pc.*borrows*))
         Res (arm.field "result_type" F)
         T0 (mg.nth 1 Res) T1 (mg.nth 2 Res)
         Evald (rc.eval-direct-args Es Flags Env Live false)
         ArgPairs (hd Evald)
         PostDrops (hd (tl Evald))
      (do (rc.load-direct-args ArgPairs 0)
          (arm.line (cn "bl " Label))
          (arm.line (cn "cbnz x1, " (value mg.*unwind*)))
          (if (= PostDrops []) skip
              (do (arm.line "stp x0, x2, [sp, #-16]!")
                  (rc.drop-list PostDrops)
                  (arm.line "ldp x0, x2, [sp], #16")))
          (let S0 (rc.slot T0)
               S1 (rc.slot T1)
            (do (rc.access "str" "x0" S0)
                (rc.access "str" "x2" S1)
                [S0 S1])))))

(define rc.remaining-clauses-free
  [] _ -> []
  [Op | Ops] Clauses ->
    (let Fields (mg.clause [(arm.field "name" Op)] Clauses)
         Body (hd (reverse Fields))
         Binders (if (= 3 (length Fields)) [(hd Fields) (mg.nth 1 Fields)] [(hd Fields)])
      (pc.union (pc.diff (pc.free Body) Binders) (rc.remaining-clauses-free Ops Clauses))))

(define rc.closures
  [] _ _ _ _ _ -> []
  [Op | Ops] Clauses Id Env Live N ->
    (let Fields (mg.clause [(arm.field "name" Op)] Clauses)
         Label (make-string "~Aop~A" Id N)
         Saved (set mg.*origins* [[Label Id] | (value mg.*origins*)])
         Explicit (if (= 3 (length Fields))
                     (set mg.*clause-keys* [[Label (mg.nth 1 Fields)] | (value mg.*clause-keys*)]) skip)
         AfterOps (pc.union (rc.remaining-clauses-free Ops Clauses) Live)
         S (rc.lambda Label (hd Fields) (arm.field "argument_type" Op)
                      (arm.field "result_type" Op) [] (hd (reverse Fields)) Env AfterOps)
      [S | (rc.closures Ops Clauses Id Env Live (+ N 1))]))

(define rc.drop-root-range
  I End -> skip where (>= I End)
  I End -> (do (rc.drop-slot ["Tuple" I]) (rc.drop-root-range (+ I 1) End)))

\\ Owned-pointer registers allocated inside a handler body, released on its landing
\\ exactly as rc.drop-root-range releases the x19 slots.
(define rc.drop-oreg-range
  I End -> skip where (>= I End)
  I End -> (do (rc.drop-slot ["Tuple" oreg (rc.reg-name (- 7 I))]) (rc.drop-oreg-range (+ I 1) End)))

(define rc.handle
  Id Effect Cs Body Env Live ->
    (let Decl (arm.lookup Effect (value mg.*effects*))
         Ops (arm.field "operations" (mg.nth 1 Decl))
         Check (if (> (length Ops) (mg.limit "max_handler_operations"))
                 (mg.reject Id (make-string "Handler has ~A operations, exceeding the limit of ~A"
                                (length Ops) (mg.limit "max_handler_operations"))) skip)
         BodyLive (pc.union (pc.free Body) Live)
         Closures (rc.closures Ops Cs Id Env BodyLive 0)
         Table (rc.aggregate Id 0 ["Tuple" | (map (function hd) Closures)] Closures)
         Pending (mg.slot ["Tuple"])
         Offset (* 8 (value mg.*words*)) Reserve (mg.reserve-words 4)
         Frame (make-string "add x0, x20, #~A" Offset)
         Outer (value mg.*unwind*) Landing (rc.lbl "Lhandler" Id)
         Installed (do (rc.access "ldr" "x1" Table)
                       (arm.lines [Frame (make-string "mov x2, #~A" (hd Decl))
                                   (make-string "add x3, x19, #~A" (* 8 (mg.nth 1 Pending)))])
                       (mg.runtime "install_handler")
                       (rc.drop-slot Table))
         RootsBefore (value mg.*roots*)
         ORegsBefore (value rc.*oregs*)
         Unwind (set mg.*unwind* Landing)
         Value (rc.expr Body Env Live)
         RootsAfter (value mg.*peak*)
         ORegsAfter (value rc.*oreg-peak*)
         Answer (mg.set-answers Cs (hd Value))
         Restore (set mg.*unwind* Outer)
         Out (rc.slot (hd Value))
      (do (rc.consume-slot "x0" Value)
          (arm.lines [(cn "b " (cn Landing "finish")) (cn Landing ":")
                      "stp x0, x1, [sp, #-16]!"])
          (rc.drop-root-range RootsBefore RootsAfter)
          (rc.drop-oreg-range ORegsBefore ORegsAfter)
          (rc.drop-branch-dead Env (pc.free Body) Live [])
          (arm.lines ["ldp x0, x1, [sp], #16"
                      (make-string "add x2, x20, #~A" Offset) "cmp x1, x2"
                      (cn "b.eq " (cn Landing "finish")) "stp x0, x1, [sp, #-16]!" "ldr x0, [x2]"])
          (mg.runtime "restore_handler")
          (arm.lines ["ldp x0, x1, [sp], #16" (cn "b " Outer) (cn Landing "finish:")])
          \\ The value passes to fen_finish_handler in x0: a pending clause continuation
          \\ consumes it, so the frame must not keep a second reference across the call.
          (arm.line (make-string "add x1, x20, #~A" Offset))
          (mg.runtime "finish_handler")
          (arm.line (cn "cbnz x1, " Outer))
          (rc.access "str" "x0" Out)
          Out)))

(define rc.perform
  Effect Op E Env Live ->
    (let S (rc.expr E Env Live) Host (mg.host-op Effect Op (value mg.*host*))
         Decl (arm.lookup Effect (value mg.*effects*))
         Method (arm.lookup Op (mg.numbered (arm.field "operations" (mg.nth 1 Decl)) 0))
      (do (rc.consume-slot "x0" S)
          (if (= Host none)
              (do (arm.lines [(make-string "mov x1, #~A" (hd Decl)) (make-string "mov x2, #~A" (hd Method))])
                  (mg.runtime "perform"))
              (arm.line (cn (if (= (value arm.*entry*) "_fenrir_entry") "bl _" "bl ") (hd Host))))
          (arm.line (cn "cbnz x1, " (value mg.*unwind*)))
          (rc.save (arm.field "result_type" (mg.nth 1 Method))))))

(define rc.scope
  Id E Env Live ->
    (let Offset (* 8 (value mg.*words*)) Reserve (mg.reserve-words 8)
         Frame (make-string "add x0, x20, #~A" Offset)
         Outer (value mg.*unwind*) Abort (rc.lbl "Labort" Id)
         Enter (do (arm.line Frame) (mg.runtime "enter_scope"))
         Catch (set mg.*unwind* Abort)
         S (rc.expr E Env Live)
         Restore (set mg.*unwind* Outer)
      (do (arm.lines [Frame "mov x1, #0"]) (mg.runtime "leave_scope")
          (arm.line "cbz x0, 3f") (arm.trap 5 Id)
          (arm.lines ["3:" (cn "b " (rc.lbl "Ljoined" Id)) (cn Abort ":") "stp x0, x1, [sp, #-16]!"
                      Frame "mov x1, #1"]) (mg.runtime "leave_scope")
          (arm.lines ["ldp x0, x1, [sp], #16" (cn "b " Outer) (cn (rc.lbl "Ljoined" Id) ":")]) S)))

(define rc.failed-cases
  [] _ _ -> done
  [[Status TrapTag] | More] Id T ->
    (let Next (rc.lbl (make-string "LawaitNext~Ax" Status) Id)
      (do (arm.lines [(make-string "cmp x1, #~A" Status) (cn "b.ne " Next)])
          (mg.task-null TrapTag "TrapCode")
          (rc.consume-slot "x0" (rc.aggregate Id 2 T [(rc.save "TrapCode")]))
          (arm.lines [(cn "b " (rc.lbl "LawaitDone" Id)) (cn Next ":")])
          (rc.failed-cases More Id T))))

(define rc.await
  Id E Env Live ->
    (let S (rc.expr E Env Live) P (mg.nth 1 (hd S)) T ["Outcome" P]
      (do (rc.access "ldr" "x0" S) (mg.runtime "await_handle")
          (arm.line "stp x0, x1, [sp, #-16]!")
          (rc.drop-slot S)
          (arm.line "ldp x0, x1, [sp], #16")
          (arm.line (cn "cbz x1, " (rc.lbl "LawaitOk" Id)))
          (rc.failed-cases [[1 1] [2 2] [4 3] [5 6] [7 5] [9 4]] Id T)
          (arm.lines ["cmp x1, #8" (cn "b.ne " (value mg.*unwind*))]) (mg.task-null 1 T)
          (arm.lines [(cn "b " (rc.lbl "LawaitDone" Id)) (cn (rc.lbl "LawaitOk" Id) ":")])
          (rc.consume-slot "x0" (rc.aggregate Id 0 T [(rc.save P)]))
          (arm.line (cn (rc.lbl "LawaitDone" Id) ":")) (rc.save T))))

(define rc.task-expr
  ["scope" Id E] Env Live -> (rc.scope Id E Env Live)
  ["await" Id E] Env Live -> (rc.await Id E Env Live)
  ["spawn" Id E] Env Live ->
    (let F (rc.expr E Env Live) T (mg.nth 2 (hd F))
      (do (rc.access "ldr" "x0" F) (arm.line (if (mg.pointer? T) "mov x1, #1" "mov x1, #0"))
          (mg.runtime "spawn_closure")
          (arm.line "stp x0, x1, [sp, #-16]!")
          (rc.drop-slot F)
          (arm.line "ldp x0, x1, [sp], #16")
          (mg.status-trap Id 3) (mg.status-trap Id 5)
          (arm.line "cbz x1, 3f") (arm.trap 7 Id) (arm.line "3:") (rc.save ["Task" T])))
  ["channel" Id T N] _ _ ->
    (do (arm.lines [(make-string "mov x0, #~A" N) (if (mg.pointer? T) "mov x1, #1" "mov x1, #0")])
        (mg.runtime "new_channel") (arm.line "cbnz x0, 3f") (arm.trap 3 Id)
        (arm.line "3:") (rc.save ["Channel" T]))
  ["send" _ Ch E] Env Live ->
    (let C (rc.expr Ch Env (pc.union (pc.free E) Live)) S (rc.expr E Env Live)
      (do (rc.access "ldr" "x0" C) (rc.access "ldr" "x1" S) (mg.runtime "send_handle")
          (arm.line "str x0, [sp, #-16]!")
          (rc.drop-slot S) (rc.drop-slot C)
          (arm.line "ldr x0, [sp], #16")
          (arm.line "cbz x0, 4f") (mg.task-null 0 "SendResult")
          (arm.lines ["b 5f" "4:"]) (mg.task-null 1 "SendResult")
          (arm.line "5:") (rc.save "SendResult")))
  ["receive" Id Ch] Env Live ->
    (let C (rc.expr Ch Env Live) P (mg.nth 1 (hd C)) T ["ReceiveResult" P]
      (do (rc.access "ldr" "x0" C) (mg.runtime "receive_handle")
          (arm.line "stp x0, x1, [sp, #-16]!")
          (rc.drop-slot C)
          (arm.line "ldp x0, x1, [sp], #16")
          (arm.line (cn "cbz x1, " (rc.lbl "LreceiveEnd" Id)))
          (rc.consume-slot "x0" (rc.aggregate Id 0 T [(rc.save P)]))
          (arm.lines [(cn "b " (rc.lbl "LreceiveDone" Id)) (cn (rc.lbl "LreceiveEnd" Id) ":")])
          (mg.task-null 1 T) (arm.line (cn (rc.lbl "LreceiveDone" Id) ":")) (rc.save T)))
  ["close" _ E] Env Live ->
    (let S (rc.expr E Env Live)
      (do (rc.access "ldr" "x0" S) (mg.runtime "close_handle") (rc.drop-slot S) (rc.unit)))
  ["cancel" _ E] Env Live ->
    (let S (rc.expr E Env Live)
      (do (rc.access "ldr" "x0" S) (mg.runtime "cancel_handle") (rc.drop-slot S) (rc.unit)))
  ["yield" _] _ _ -> (do (mg.runtime "root_yield") (rc.unit))
  ["now" _] _ _ -> (do (mg.runtime "root_now") (rc.save "I64"))
  ["sleep" Id E] Env Live ->
    (do (rc.access "ldr" "x0" (rc.expr E Env Live)) (mg.runtime "root_sleep")
        (mg.status-trap Id 9) (arm.line "cbz x1, 3f") (arm.trap 1 Id)
        (arm.line "3:") (rc.unit))
  E _ _ -> (error "unsupported RC native task expression ~A" (hd E)))

(define rc.unit
  -> (do (arm.line "mov x0, #0") (rc.save "Unit")))

\\ Fused conditional branch: evaluate boolean expression Cond and branch to Label if FALSE.
(define rc.inv-cond
  "eq" -> "b.ne " "lt" -> "b.ge " "le" -> "b.gt " "gt" -> "b.le " "ge" -> "b.lt ")

(define rc.branch-false
  ["prim" _ Op A ["int" _ N]] Env Live Label ->
    (let L (rc.expr A Env Live)
      (do (rc.access "ldr" "x1" L) (arm.line (make-string "cmp x1, #~A" N))
          (arm.line (cn (rc.inv-cond Op) Label))))
    where (and (element? Op ["eq" "lt" "le" "gt" "ge"]) (rc.small-imm? N))
  ["prim" _ Op A B] Env Live Label ->
    (let L (rc.expr A Env (pc.union (pc.free B) Live))
         R (rc.expr B Env Live)
      (if (mg.pointer? (hd L))
          (do (rc.access "ldr" "x1" L) (rc.access "ldr" "x0" R) (mg.runtime "equal")
              (arm.line "str x0, [sp, #-16]!") (rc.drop-slot R) (rc.drop-slot L)
              (arm.line "ldr x0, [sp], #16") (arm.line (cn "cbz x0, " Label)))
          (do (rc.access "ldr" "x1" L) (rc.access "ldr" "x0" R)
              (arm.line "cmp x1, x0") (arm.line (cn (rc.inv-cond Op) Label)))))
    where (element? Op ["eq" "lt" "le" "gt" "ge"])
  ["prim" _ "not" A] Env Live Label ->
    (let S (rc.expr A Env Live)
      (do (rc.access "ldr" "x0" S) (arm.line (cn "cbnz x0, " Label))))
  C Env Live Label ->
    (let S (rc.expr C Env Live)
      (do (rc.access "ldr" "x0" S) (arm.line (cn "cbz x0, " Label)))))

\\ Borrowed operand read: if E is a variable that is borrowed or stays live in Live,
\\ return [Slot false] (do NOT dup, do NOT drop after). Otherwise evaluate owned [Slot true].
(define rc.eval-borrowed
  ["var" _ V] Env Live ->
    (let S (arm.lookup V Env)
      (if (or (not (rc.slot-owned? S)) (element? V Live))
          [S false]
          [S true]))
  E Env Live -> [(rc.expr E Env Live) true])

(define rc.eval-borrowed-before
  ["var" _ V] B Env Live ->
    (let S (arm.lookup V Env)
      (if (and (rc.slot-owned? S) (and (element? V (pc.free B)) (not (element? V Live))))
          [(rc.expr ["var" "" V] Env (pc.union (pc.free B) Live)) true]
          (rc.eval-borrowed ["var" "" V] Env (pc.union (pc.free B) Live))))
  A B Env Live -> (rc.eval-borrowed A Env (pc.union (pc.free B) Live)))

(define rc.expression
  ["handle" Id Effect Cs Body] Env Live -> (rc.handle Id Effect Cs Body Env Live)
  ["perform" _ Effect Op E] Env Live -> (rc.perform Effect Op E Env Live)
  E Env Live -> (rc.use E Env Live) where (and (not (value mg.*tasks*)) (and (= (hd E) "discontinue") (mg.use? E)))
  [Tag Id | _] _ _ -> (mg.reject Id (make-string "Unsupported clause continuation following ~A in this context" Tag))
                      where (element? Tag ["resume" "discontinue"])
  ["lambda" Id Param Arg Result Effects _ Body] Env Live -> (rc.lambda Id Param Arg Result Effects Body Env Live)
  ["apply" _ E A] Env Live ->
    (let F (rc.expr E Env (pc.union (pc.free A) Live))
         Arg (rc.expr A Env Live)
      (do (rc.consume-slot "x0" Arg) (rc.consume-slot "x1" F)
          (arm.lines ["ldr x2, [x1, #8]" "blr x2" (cn "cbnz x1, " (value mg.*unwind*))])
          (rc.save (mg.nth 2 (hd F)))))
  ["emit" _ Name E] Env Live ->
    (let B (rc.eval-borrowed E Env Live) S (hd B) Drop (hd (tl B))
      (do (mg.write (make-string "emit ~A: " (json.stringify Name [])))
          (rc.access "ldr" "x0" S) (arm.line (cn "bl " (mg.printer (hd S))))
          (if Drop (rc.drop-slot S) skip)
          (if (value mg.*tasks*) (do (mg.write " (task ") (mg.runtime "print_task_id") (mg.write ")")) skip)
          (mg.write (n->string 10)) (arm.line "mov x0, #0") (rc.save "Unit")))
  ["bytes" Id Hex] _ _ ->
    (do (mg.byte-literal Id Hex) (mg.address (cn "Lbytes" Id)) (rc.save "Bytes"))
  ["prim" _ "bytes_length" E] Env Live ->
    (let B (rc.eval-borrowed E Env Live) S (hd B) Drop (hd (tl B))
      (do (rc.access "ldr" "x0" S) (arm.line "ldr x0, [x0, #8]")
          (if Drop (do (arm.line "str x0, [sp, #-16]!") (rc.drop-slot S) (arm.line "ldr x0, [sp], #16")) skip)
          (rc.save "I64")))
  ["prim" Id "bytes_index" A B] Env Live ->
    (let BA (rc.eval-borrowed-before A B Env Live) S (hd BA) Drop (hd (tl BA))
         I (rc.expr B Env Live)
      (do (rc.access "ldr" "x0" S) (rc.access "ldr" "x1" I) (mg.runtime "bytes_index")
          (if Drop (do (arm.line "str x0, [sp, #-16]!") (rc.drop-slot S) (arm.line "ldr x0, [sp], #16")) skip)
          (arm.line "tbz x0, #63, 3f") (arm.trap 4 Id) (arm.line "3:") (rc.save "I64")))
  ["prim" Id "bytes_concat" A B] Env Live ->
    (let BA (rc.eval-borrowed-before A B Env Live) L (hd BA) DropL (hd (tl BA))
         BB (rc.eval-borrowed B Env Live) R (hd BB) DropR (hd (tl BB))
      (do (rc.access "ldr" "x0" L) (rc.access "ldr" "x1" R) (mg.runtime "bytes_concat")
          (if (or DropL DropR)
              (do (arm.line "str x0, [sp, #-16]!")
                  (if DropR (rc.drop-slot R) skip) (if DropL (rc.drop-slot L) skip)
                  (arm.line "ldr x0, [sp], #16"))
              skip)
          (arm.line "cbnz x0, 3f") (arm.trap 3 Id) (arm.line "3:") (rc.save "Bytes")))
  ["int" _ N] _ _ -> (do (rc.literal-words (arm.words N)) (rc.save "I64"))
  ["bool" _ B] _ _ -> (do (arm.line (if (= B true) "mov x0, #1" "mov x0, #0")) (rc.save "Bool"))
  ["unit" _] _ _ -> (do (arm.line "mov x0, #0") (rc.save "Unit"))
  ["var" _ V] Env Live -> (rc.var V Env Live)
  ["let" _ V E Body] Env Live ->
    (let AfterE (pc.union (pc.remove V (pc.free Body)) Live)
         S (rc.expr E Env AfterE)
      (if (pc.live? V Body)
          (rc.expr Body [[V S] | Env] Live)
          (do (rc.drop-slot S) (rc.expr Body Env Live))))
  ["let-unbox2" _ V0 V1 Name Arg Body] Env Live ->
    (let After (pc.union (pc.remove V0 (pc.remove V1 (pc.free Body))) Live)
         Pair (rc.direct-call-unbox2 Name (tl (tl Arg)) Env After)
         S0 (hd Pair) S1 (hd (tl Pair))
         Env1 (if (pc.live? V0 Body) [[V0 S0] | Env] (do (rc.drop-slot S0) Env))
         Env2 (if (pc.live? V1 Body) [[V1 S1] | Env1] (do (rc.drop-slot S1) Env1))
      (rc.expr Body Env2 Live))
  ["tuple" Id | Es] Env Live ->
    (let E ["tuple" Id | Es] Literal (mg.static E)
      (if (= Literal none)
          (let Slots (rc.eval-list Es Env Live)
            (rc.aggregate Id 0 ["Tuple" | (map (function hd) Slots)] Slots))
          (do (mg.address (mg.nth 1 Literal)) (rc.save (hd Literal)))))
  ["construct" Id T Name | Es] Env Live ->
    (let Type (if (= T "TrapCode") T ["Data" T]) Tag (hd (mg.variant Name Type))
         E ["construct" Id T Name | Es] Literal (mg.static E)
      (if (= Literal none)
          (rc.aggregate Id Tag Type (rc.eval-list Es Env Live))
          (do (mg.address (mg.nth 1 Literal)) (rc.save (hd Literal)))))
  ["construct-reuse" Id TokVar T Name | Es] Env Live ->
    (let Type (if (= T "TrapCode") T ["Data" T]) Tag (hd (mg.variant Name Type))
         Slots (rc.eval-list Es Env (pc.union [TokVar] Live))
      (rc.construct-reuse Id TokVar Type Tag Slots Env))
  ["project" _ ["tuple" _ | Es] Index] Env Live ->
    (let I (mg.index Index 0)
         Slots (rc.eval-list Es Env Live)
      (rc.pick-and-drop Slots I 0))
  ["project" _ E Index] Env Live ->
    (let B (rc.eval-borrowed E Env Live) S (hd B) Drop (hd (tl B))
         I (mg.index Index 0) FT (mg.nth I (tl (hd S)))
      (do (rc.access "ldr" "x0" S) (arm.line (make-string "ldr x0, [x0, #~A]" (+ 8 (* 8 I))))
          (if (not Drop)
              (do (if (mg.pointer? FT) (rc.dup-x0) skip) (rc.save FT))
              (if (mg.pointer? FT)
                  (let Out (rc.save FT)
                    (do (rc.consume-slot "x0" S)
                        (arm.line (make-string "mov x1, #~A" (pc.pow2 I)))
                        (mg.runtime "split_drop") Out))
                  (do (arm.line "str x0, [sp, #-16]!") (rc.drop-slot S)
                      (arm.line "ldr x0, [sp], #16") (rc.save FT))))))
  ["prim" Id "neg" E] Env Live ->
    (do (rc.access "ldr" "x0" (rc.expr E Env Live)) (arm.checked "negs x0, x0" Id) (rc.save "I64"))
  ["prim" _ "not" E] Env Live ->
    (do (rc.access "ldr" "x0" (rc.expr E Env Live)) (arm.lines ["cmp x0, #0" "cset x0, eq"]) (rc.save "Bool"))
  ["prim" Id "add" A ["int" _ N]] Env Live ->
    (do (rc.access "ldr" "x1" (rc.expr A Env Live))
        (arm.checked (make-string "adds x0, x1, #~A" N) Id) (rc.save "I64"))
    where (rc.small-imm? N)
  ["prim" Id "sub" A ["int" _ N]] Env Live ->
    (do (rc.access "ldr" "x1" (rc.expr A Env Live))
        (arm.checked (make-string "subs x0, x1, #~A" N) Id) (rc.save "I64"))
    where (rc.small-imm? N)
  ["prim" Id "div" A ["int" _ N]] Env Live ->
    (do (rc.access "ldr" "x1" (rc.expr A Env Live))
        (rc.emit-const-div (mg.index N 0)) (rc.save "I64"))
    where (rc.pos-i31? N)
  ["prim" Id "eq" A B] Env Live ->
    (let BA (rc.eval-borrowed-before A B Env Live) L (hd BA) DropL (hd (tl BA))
         BB (rc.eval-borrowed B Env Live) R (hd BB) DropR (hd (tl BB))
      (if (mg.pointer? (hd L))
          (do (rc.access "ldr" "x1" L) (rc.access "ldr" "x0" R) (mg.runtime "equal")
              (if (or DropL DropR)
                  (do (arm.line "str x0, [sp, #-16]!")
                      (if DropR (rc.drop-slot R) skip) (if DropL (rc.drop-slot L) skip)
                      (arm.line "ldr x0, [sp], #16"))
                  skip)
              (rc.save "Bool"))
          (do (rc.access "ldr" "x1" L) (rc.access "ldr" "x0" R) (arm.binary "eq" Id) (rc.save "Bool"))))
  ["prim" Id Op A B] Env Live ->
    (let L (rc.expr A Env (pc.union (pc.free B) Live)) R (rc.expr B Env Live)
      (do (rc.access "ldr" "x1" L) (rc.access "ldr" "x0" R) (arm.binary Op Id)
          (rc.save (if (element? Op ["eq" "lt" "le" "gt" "ge"]) "Bool" "I64"))))
  ["call" _ Name Arg] Env Live -> (rc.direct-call Name (tl (tl Arg)) Env Live false) where (mg.direct Name Arg)
  ["call" _ Name E] Env Live ->
    (let Arg (rc.expr E Env Live) F (arm.lookup Name (value mg.*functions*))
      (do (rc.consume-slot "x0" Arg) (arm.line (cn "bl Lfn" (arm.field "id" F)))
          (arm.line (cn "cbnz x1, " (value mg.*unwind*)))
          (rc.save (arm.field "result_type" F))))
  ["if" Id E Yes No] Env Live ->
    (let LiveY (pc.union (pc.free Yes) Live)
         LiveN (pc.union (pc.free No) Live)
         BothLive (pc.union LiveY LiveN)
         SaveR (value mg.*roots*) SaveW (value mg.*words*) SaveG (value rc.*regs*)
         Branch (rc.branch-false E Env BothLive (rc.lbl "Lelse" Id))
         DropY (rc.drop-branch-dead Env BothLive LiveY [])
         Y (rc.expr Yes Env Live)
         Reset1 (do (set mg.*roots* SaveR) (set mg.*words* SaveW) (set rc.*regs* SaveG))
         Out (rc.slot (hd Y))
         SaveR2 (value mg.*roots*) SaveW2 (value mg.*words*) SaveG2 (value rc.*regs*)
      (do (rc.consume-slot "x0" Y) (rc.access "str" "x0" Out)
          (arm.lines [(cn "b " (rc.lbl "Lendif" Id)) (cn (rc.lbl "Lelse" Id) ":")])
          (rc.drop-branch-dead Env BothLive LiveN [])
          (rc.consume-slot "x0" (rc.expr No Env Live)) (rc.access "str" "x0" Out)
          (set mg.*roots* SaveR2) (set mg.*words* SaveW2) (set rc.*regs* SaveG2)
          (arm.line (cn (rc.lbl "Lendif" Id) ":")) Out))
  ["match-rc" Id Consumed ["var" _ V] | Arms] Env Live ->
    (let S (arm.lookup V Env)
         AllArmsLive (pc.union (pc.free-arms Arms) Live)
         KnownUnique (and Consumed (element? V (value rc.*known-unique*)))
      (do (rc.access "ldr" "x0" S) (arm.line "ldrh w0, [x0, #4]")
          (rc.dispatch Arms (hd S) Id)
          (let Out (rc.arms Arms S V KnownUnique Id Env AllArmsLive Live none)
               End (arm.line (cn (rc.lbl "Lmatched" Id) ":")) Out)))
  ["match-rc" Id _ E | Arms] Env Live ->
    (let AllArmsLive (pc.union (pc.free-arms Arms) Live)
         S (rc.expr E Env AllArmsLive)
      (do (rc.access "ldr" "x0" S) (arm.line "ldrh w0, [x0, #4]")
          (rc.dispatch Arms (hd S) Id)
          (let Out (rc.arms Arms S "" false Id Env AllArmsLive Live none)
               End (arm.line (cn (rc.lbl "Lmatched" Id) ":")) Out)))
  E Env Live -> (rc.task-expr E Env Live) where (value mg.*tasks*)
  E _ _ -> (error "unsupported RC expression ~A" (hd E)))

(define rc.pick-and-drop
  [S | Ss] I I -> (do (rc.drop-list Ss) S)
  [S | Ss] Target I -> (do (rc.drop-slot S) (rc.pick-and-drop Ss Target (+ I 1))))

(define rc.drop-list
  [] -> done
  [S | Ss] -> (do (rc.drop-slot S) (rc.drop-list Ss)))

(define rc.payload
  ["resume" _ _ Arg] Env Live -> (rc.expr Arg Env Live)
  ["discontinue" Id _] Env Live -> (rc.expr ["unit" Id] Env Live))

(define rc.use
  E Env Live ->
    (let S (rc.payload E Env Live)
      (do (arm.line (if (= (hd E) "resume") "mov x0, #1" "mov x0, #2"))
          (mg.runtime "use_resumption") (arm.line "cbnz x0, 3f")
          (arm.trap 6 (mg.nth 1 E)) (arm.line "3:") S)))

(define rc.before
  [] Env _ -> Env
  [[V E] | Rest] Env Live ->
    (let After (pc.union (rc.free-before Rest) Live)
         S (rc.expr E Env After)
      (rc.before Rest [[V S] | Env] Live)))

(define rc.free-before
  [] -> []
  [[V E] | Rest] -> (pc.union (pc.free E) (pc.remove V (rc.free-before Rest))))

(define rc.deferred
  Id V Use Body Env Live ->
    (let BodyLive (pc.remove V (pc.free Body))
         S (rc.payload Use Env (pc.union BodyLive Live))
         Resume (= (hd Use) "resume")
         T (arm.lookup (value mg.*key*) (value mg.*answers*))
         Label (cn Id "after")
         Saved (set mg.*origins* [[Label (mg.nth 1 Use)] | (value mg.*origins*)])
         F (rc.lambda Label V (if Resume T "Unit") T [] Body Env Live)
      (do (rc.access "ldr" "x0" F) (mg.runtime (if Resume "defer_clause" "defer_abandon"))
          (arm.line "str x0, [sp, #-16]!") (rc.drop-slot F) (arm.line "ldr x0, [sp], #16")
          (arm.line "cbz x0, 3f") (arm.trap 3 (mg.nth 1 Use)) (arm.line "3:")
          (rc.return-value S))))

(define rc.return-value
  S -> (do (rc.consume-slot "x0" S)
           (if (= (value rc.*trmc-acc*) none) skip
               (do (rc.access "ldr" "x2" (value rc.*trmc-hole*))
                   (arm.lines ["cbz x2, 1f" "str x0, [x2]"])
                   (rc.consume-slot "x0" (value rc.*trmc-acc*))
                   (arm.line "1:")))
           (arm.line "mov x1, #0") (arm.line (cn "b " (value mg.*return*)))))

\\ ---- TRMC (Tail Recursion Modulo Cons) ----

(define rc.trmc-hole-idx
  _ [] _ -> -1
  Name [["call" _ Name Arg] | Rest] I ->
    (if (and (mg.direct Name Arg) (= (hp.count-calls-list Name Rest) 0)) I -1)
  Name [E | Rest] I ->
    (if (> (hp.count-calls Name E) 0) -1 (rc.trmc-hole-idx Name Rest (+ I 1))))

(define rc.has-trmc-arms?
  _ [] -> false
  Name [[_ _ Body _ _] | Arms] -> (or (rc.has-trmc? Name Body) (rc.has-trmc-arms? Name Arms)))

(define rc.has-trmc?
  Name ["construct" _ _ _ | Es] -> (>= (rc.trmc-hole-idx Name Es 0) 0)
  Name ["construct-reuse" _ _ _ _ | Es] -> (>= (rc.trmc-hole-idx Name Es 0) 0)
  Name ["if" _ _ Y N] -> (or (rc.has-trmc? Name Y) (rc.has-trmc? Name N))
  Name ["let" _ _ _ Body] -> (rc.has-trmc? Name Body)
  Name ["let-unbox2" _ _ _ _ _ Body] -> (rc.has-trmc? Name Body)
  Name ["match-rc" _ _ _ | Arms] -> (rc.has-trmc-arms? Name Arms)
  _ _ -> false)

(define rc.trmc-eval-fields
  [] _ _ _ _ -> []
  [_ | Es] HoleIdx HoleIdx Env Live ->
    [["Tuple" trmc-hole] | (rc.trmc-eval-fields Es HoleIdx (+ HoleIdx 1) Env Live)]
  [E | Es] HoleIdx I Env Live ->
    (let NextLive (pc.union (pc.free-list Es) Live)
         S (rc.expr E Env NextLive)
      [S | (rc.trmc-eval-fields Es HoleIdx (+ I 1) Env Live)]))

(define rc.trmc-move-fields
  [] _ -> done
  [[_ trmc-hole] | Ss] I ->
    (do (arm.line (make-string "str xzr, [x0, #~A]" (+ 8 (* 8 I))))
        (rc.trmc-move-fields Ss (+ I 1)))
  [S | Ss] I ->
    (do (rc.consume-slot "x2" S)
        (arm.line (make-string "str x2, [x0, #~A]" (+ 8 (* 8 I))))
        (rc.trmc-move-fields Ss (+ I 1))))

(define rc.trmc-step
  Id TokOpt T CName Es HoleIdx Env Live ->
    (let HoleCall (mg.nth HoleIdx Es)
         HoleArg (mg.nth 3 HoleCall)
         ArgLive (pc.union (pc.free HoleArg) Live)
         Slots (rc.trmc-eval-fields Es HoleIdx 0 Env ArgLive)
         Type (if (= T "TrapCode") T ["Data" T])
         Tag (hd (mg.variant CName Type))
         Mask (rc.mask Slots)
         LReuse (rc.lbl "Lreuse" Id)
         LFill (rc.lbl "Lfill" Id)
      (do (if (= TokOpt none)
              (rc.alloc-inline Id Mask Tag (length Slots))
              (let TokSlot (arm.lookup TokOpt Env)
                   KnownNonNull (element? TokOpt (value rc.*nonnull-toks*))
                (do (rc.consume-slot "x4" TokSlot)
                    (if KnownNonNull
                        (arm.lines ["mov x0, x4"
                                    (make-string "mov w1, #~A" Tag) "strh w1, [x0, #4]"
                                    (make-string "mov w2, #~A" Mask) "strb w2, [x0, #6]"])
                        (do (arm.line (cn "cbnz x4, " LReuse))
                            (rc.alloc-inline Id Mask Tag (length Slots))
                            (arm.lines [(cn "b " LFill) (cn LReuse ":")
                                        "mov x0, x4"
                                        (make-string "mov w1, #~A" Tag) "strh w1, [x0, #4]"
                                        (make-string "mov w2, #~A" Mask) "strb w2, [x0, #6]"
                                        (cn LFill ":")]))))))
          (rc.zero-tail-fields (length Slots))
          (rc.trmc-move-fields Slots 0)
          (rc.access "ldr" "x2" (value rc.*trmc-hole*))
          (arm.lines ["cbz x2, 1f" "str x0, [x2]" "b 2f" "1:"])
          (rc.access "str" "x0" (value rc.*trmc-acc*))
          (arm.lines ["2:" (make-string "add x2, x0, #~A" (+ 8 (* 8 HoleIdx)))])
          (rc.access "str" "x2" (value rc.*trmc-hole*))
          (rc.direct-call (value rc.*fn-name*) (tl (tl HoleArg)) Env Live true))))

(define rc.clause-tail
  E Env Live -> (rc.return-value (rc.use E Env Live)) where (mg.use? E)
  ["let" Id V Use Body] Env Live -> (rc.deferred Id V Use Body Env Live) where (mg.use? Use)
  E Env Live -> (rc.context-tail (arm.verify (arm.split E (value mg.*key*) (value mg.*tasks*) false) (value mg.*key*)) E Env Live))

(define rc.context-tail
  none E Env Live -> (rc.tail-body E Env Live)
  [split Before Use V After] E Env Live ->
    (let BodyLive (pc.union (pc.free Use) (pc.remove V (pc.free After)))
      (rc.deferred (mg.nth 1 E) V Use After (rc.before Before Env (pc.union BodyLive Live)) Live)))

(define rc.tail
  E Env Live -> (if (= none (value mg.*key*)) (rc.tail-body E Env Live) (rc.clause-tail E Env Live)))

(define rc.tail-body
  ["construct" Id T CName | Es] Env Live ->
    (let H (rc.trmc-hole-idx (value rc.*fn-name*) Es 0)
      (if (>= H 0)
          (rc.trmc-step Id none T CName Es H Env Live)
          (rc.return-value (rc.expr ["construct" Id T CName | Es] Env Live))))
    where (not (= (value rc.*trmc-acc*) none))
  ["construct-reuse" Id Tok T CName | Es] Env Live ->
    (let H (rc.trmc-hole-idx (value rc.*fn-name*) Es 0)
      (if (>= H 0)
          (rc.trmc-step Id Tok T CName Es H Env Live)
          (rc.return-value (rc.expr ["construct-reuse" Id Tok T CName | Es] Env Live))))
    where (not (= (value rc.*trmc-acc*) none))
  ["call" _ Name Arg] Env Live -> (rc.direct-call Name (tl (tl Arg)) Env Live true)
    where (and (mg.direct Name Arg) (or (= (value rc.*trmc-acc*) none) (= Name (value rc.*fn-name*))))
  ["apply" _ E A] Env Live ->
    (let F (rc.expr E Env (pc.union (pc.free A) Live))
         Arg (rc.expr A Env Live)
      (do (rc.consume-slot "x0" Arg) (rc.consume-slot "x1" F)
          (rc.pop-frame) (arm.lines ["ldr x2, [x1, #8]" "br x2"])))
    where (= (value rc.*trmc-acc*) none)
  ["match-rc" Id Consumed ["var" _ V] | Arms] Env Live ->
    (let S (arm.lookup V Env)
         AllArmsLive (pc.union (pc.free-arms Arms) Live)
         KnownUnique (and Consumed (element? V (value rc.*known-unique*)))
      (do (rc.access "ldr" "x0" S) (arm.line "ldrh w0, [x0, #4]")
          (rc.dispatch Arms (hd S) Id)
          (rc.tail-arms Arms S V KnownUnique Id Env AllArmsLive Live)))
  ["match-rc" Id _ E | Arms] Env Live ->
    (let AllArmsLive (pc.union (pc.free-arms Arms) Live)
         S (rc.expr E Env AllArmsLive)
      (do (rc.access "ldr" "x0" S) (arm.line "ldrh w0, [x0, #4]")
          (rc.dispatch Arms (hd S) Id)
          (rc.tail-arms Arms S "" false Id Env AllArmsLive Live)))
  ["call" _ Name E] Env Live ->
    (do (rc.consume-slot "x0" (rc.expr E Env Live)) (rc.pop-frame)
        (arm.line (cn "b Lfn" (arm.field "id" (arm.lookup Name (value mg.*functions*))))))
    where (= (value rc.*trmc-acc*) none)
  ["if" Id C Yes No] Env Live ->
    (let LiveY (pc.union (pc.free Yes) Live)
         LiveN (pc.union (pc.free No) Live)
         BothLive (pc.union LiveY LiveN)
         SaveR (value mg.*roots*) SaveW (value mg.*words*) SaveG (value rc.*regs*)
         Branch (rc.branch-false C Env BothLive (rc.lbl "Lelse" Id))
      (do (rc.drop-branch-dead Env BothLive LiveY [])
          (rc.tail Yes Env Live)
          (set mg.*roots* SaveR) (set mg.*words* SaveW) (set rc.*regs* SaveG)
          (arm.line (cn (rc.lbl "Lelse" Id) ":"))
          (rc.drop-branch-dead Env BothLive LiveN [])
          (rc.tail No Env Live)))
  ["tuple" _ E0 E1] Env Live ->
    (let S0 (rc.expr E0 Env (pc.union (pc.free E1) Live))
         S1 (rc.expr E1 Env Live)
      (do (rc.consume-slot "x0" S0)
          (rc.consume-slot "x2" S1)
          (arm.line "mov x1, #0")
          (arm.line (cn "b " (value mg.*return*)))))
    where (value rc.*unbox2*)
  ["let-unbox2" _ V0 V1 Name Arg Body] Env Live ->
    (let After (pc.union (pc.remove V0 (pc.remove V1 (pc.free Body))) Live)
         Pair (rc.direct-call-unbox2 Name (tl (tl Arg)) Env After)
         S0 (hd Pair) S1 (hd (tl Pair))
         Env1 (if (pc.live? V0 Body) [[V0 S0] | Env] (do (rc.drop-slot S0) Env))
         Env2 (if (pc.live? V1 Body) [[V1 S1] | Env1] (do (rc.drop-slot S1) Env1))
      (rc.tail Body Env2 Live))
  ["let" _ V E Body] Env Live ->
    (let AfterE (pc.union (pc.remove V (pc.free Body)) Live)
         S (rc.expr E Env AfterE)
      (if (pc.live? V Body)
          (rc.tail Body [[V S] | Env] Live)
          (do (rc.drop-slot S) (rc.tail Body Env Live))))
  E Env Live -> (rc.return-value (rc.expr E Env Live)))

(define rc.copy-captures
  [] _ -> done
  [[_ S] | Cs] I -> (do (arm.line (make-string "ldr x3, [x1, #~A]" (+ 8 (* 8 I))))
                        (rc.access "str" "x3" S)
                        (rc.copy-captures Cs (+ I 1))))

(define rc.incoming
  [] _ -> done
  [[_ S] | Ss] I -> (do (rc.access "str" (make-string "x~A" (+ I 8)) S)
                        (rc.incoming Ss (+ I 1))))

(define rc.reg-pairs
  N -> (if (<= N 0) 0 (if (<= N 2) 1 (if (<= N 4) 2 (if (<= N 6) 3 4)))))

(define rc.push-regs
  0 -> done
  1 -> (arm.line "stp x21, x22, [sp, #-16]!")
  2 -> (arm.lines ["stp x21, x22, [sp, #-16]!" "stp x23, x24, [sp, #-16]!"])
  3 -> (arm.lines ["stp x21, x22, [sp, #-16]!" "stp x23, x24, [sp, #-16]!" "stp x25, x26, [sp, #-16]!"])
  4 -> (arm.lines ["stp x21, x22, [sp, #-16]!" "stp x23, x24, [sp, #-16]!"
                   "stp x25, x26, [sp, #-16]!" "stp x27, x28, [sp, #-16]!"]))

(define rc.pop-regs
  0 -> done
  1 -> (arm.line "ldp x21, x22, [sp], #16")
  2 -> (arm.lines ["ldp x23, x24, [sp], #16" "ldp x21, x22, [sp], #16"])
  3 -> (arm.lines ["ldp x25, x26, [sp], #16" "ldp x23, x24, [sp], #16" "ldp x21, x22, [sp], #16"])
  4 -> (arm.lines ["ldp x27, x28, [sp], #16" "ldp x25, x26, [sp], #16"
                   "ldp x23, x24, [sp], #16" "ldp x21, x22, [sp], #16"]))

(define rc.zero-oregs
  0 -> done
  N -> (do (arm.line (make-string "mov ~A, xzr" (rc.reg-name (- 8 N))))
           (rc.zero-oregs (- N 1))))

(define rc.drop-oregs
  0 -> done
  N -> (let R (rc.reg-name (- 8 N))
         (do (arm.lines [(make-string "mov x0, ~A" R) (make-string "mov ~A, xzr" R)])
             (rc.drop-x0)
             (rc.drop-oregs (- N 1)))))

(define rc.emit-pop-frame
  -> (let Pairs (if (> (value rc.*oreg-peak*) 0) 4 (rc.reg-pairs (value rc.*reg-peak*)))
          Size (* 8 (+ (value mg.*peak*) (value mg.*word-peak*)))
          NeedFP (or (> Size 0) (value mg.*link*))
       (do (if (value mg.*link*) (mg.runtime "leave_result") skip)
           (if NeedFP
               (arm.line (make-string "sub sp, x29, #~A" (+ 16 (* 16 Pairs))))
               (if (> Pairs 0) (arm.line (make-string "sub sp, x29, #~A" (* 16 Pairs))) skip))
           (rc.pop-regs Pairs)
           (if NeedFP (arm.line "ldp x19, x20, [sp], #16") skip)
           (arm.line "ldp x29, x30, [sp], #16"))))

(define rc.pop-frame
  -> (if (= (value arm.*buffer*) none)
         (rc.emit-pop-frame)
         (arm.line "RC_POP_FRAME")))

(define rc.emit-body
  [] -> done
  ["RC_POP_FRAME" | Rest] -> (do (rc.emit-pop-frame) (rc.emit-body Rest))
  ["UNLINK_ROOTS" | Rest] -> (do (mg.unlink) (rc.emit-body Rest))
  [L | Rest] -> (do (arm.line L) (rc.emit-body Rest)))

(define rc.frame
  Roots Words RegPeak IsLambda ->
    (let Size (* 8 (+ Roots Words))
         Pairs (if (> (value rc.*oreg-peak*) 0) 4 (rc.reg-pairs RegPeak))
         NeedFP (or (> Size 0) (value mg.*link*))
      (do (arm.lines ["stp x29, x30, [sp, #-16]!" "mov x29, sp"])
          (if NeedFP (arm.line "stp x19, x20, [sp, #-16]!") skip)
          (rc.push-regs Pairs)
          (rc.zero-oregs (value rc.*oreg-peak*))
          (if (value mg.*link*) (arm.line "sub sp, sp, #32") skip)
          (if (> Size 0)
              (arm.lines [(make-string "mov x3, #~A" (+ Size 15)) "and x3, x3, #-16"
                          "sub sp, sp, x3" "mov x19, sp"
                          (make-string "mov x2, #~A" (* Roots 8)) "add x20, x19, x2"])
              skip)
          (if (> Roots 0) (rc.clear-fast Roots 0) skip)
          (if (= (value mg.*fields*) none)
              (rc.access "str" "x0" (value mg.*argument*))
              (rc.incoming (value mg.*fields*) 0))
          (if (not IsLambda)
              skip
              (if (= (value mg.*capture-slots*) [])
                  (do (arm.line "mov x0, x1") (rc.drop-x0))
                  (do (rc.copy-captures (value mg.*capture-slots*) 1)
                      (arm.lines ["mov x0, x1"
                                  (make-string "mov x1, #~A" (* 2 (rc.mask (map (/. C (hd (tl C))) (value mg.*capture-slots*)))))])
                      (mg.runtime "split_drop"))))
          \\ Lambda capture setup can call split_drop or drop_slow. Recompute
          \\ the root frame below x19/x20 and the saved register pairs after
          \\ those calls instead of retaining its address in caller-saved x5.
          (if (value mg.*link*)
              (do (arm.lines [(make-string "sub x0, x29, #~A" (+ 48 (* 16 Pairs)))
                              "mov x1, x19" (make-string "mov x2, #~A" Roots)])
                  (mg.runtime "enter"))
              skip))))

(define rc.emit-unwind
  Id Peak ->
    (let OP (value rc.*oreg-peak*)
      (do (arm.line (make-string "Lunwind~A:" Id))
          (if (or (> Peak 0) (> OP 0))
              (do (arm.line "stp x0, x1, [sp, #-16]!")
                  (if (> Peak 0)
                      (do (arm.lines ["mov x0, x19" (make-string "mov x1, #~A" Peak)])
                          (mg.runtime "drop_frame"))
                      skip)
                  (rc.drop-oregs OP)
                  (arm.line "ldp x0, x1, [sp], #16"))
              skip)
          (rc.emit-pop-frame)
          (arm.line "ret"))))

(define rc.alloc-params
  [] _ -> []
  [[V T] | Rest] [true | Flags] -> [[V (rc.slot-scalar T)] | (rc.alloc-params Rest Flags)]
  [[V T] | Rest] [_ | Flags] -> [[V (rc.slot T)] | (rc.alloc-params Rest Flags)]
  [[V T] | Rest] [] -> [[V (rc.slot T)] | (rc.alloc-params Rest [])])

(define rc.borrowed-names
  [] _ -> []
  [[V _] | Rest] [true | Flags] -> [V | (rc.borrowed-names Rest Flags)]
  [_ | Rest] [_ | Flags] -> (rc.borrowed-names Rest Flags)
  _ [] -> [])

(define rc.any-true?
  [] -> false
  [true | _] -> true
  [_ | Rest] -> (rc.any-true? Rest))

(define rc.drop-boxed-borrowed
  [] _ -> done
  [true | Flags] I ->
    (do (arm.line (make-string "ldr x0, [sp, #~A]" (+ 16 (* 8 I))))
        (rc.drop-x0)
        (rc.drop-boxed-borrowed Flags (+ I 1)))
  [_ | Flags] I -> (rc.drop-boxed-borrowed Flags (+ I 1)))

(define rc.emit-function
  F Entry Captures Label IsLambda ->
    (let Id (arm.field "id" F)
         Name (arm.field "name" F)
         Epilogue (set mg.*return* (cn "Lreturn" Id))
         Self (set mg.*self* Name)
         Loops (set mg.*loops* false)
         Key (set mg.*key* (mg.optional Id (value mg.*clause-keys*) none))
         Unbox2 (set rc.*unbox2* (and (not IsLambda) (not (= (mg.optional Name (value hp.*unbox2-fns*) none) none))))
         Unwind (set mg.*unwind* (cn "Lunwind" Id))
         WordPeak (set mg.*word-peak* 0) Peak (set mg.*peak* 0) Roots (set mg.*roots* 0) Words (set mg.*words* 0)
         RegPeak (set rc.*reg-peak* 0) Regs (set rc.*regs* 0)
         ORegPeak (set rc.*oreg-peak* 0) ORegs (set rc.*oregs* 0)
         Shape (mg.optional Name (value mg.*shapes*) none)
         BorrowFlags (if (or (= Shape none) IsLambda) [] (pc.borrow-entry Name (value pc.*borrows*)))
         BorrowedVars (if (= Shape none) [] (rc.borrowed-names (hd Shape) BorrowFlags))
         Arg (set mg.*argument* (if (= Shape none) (rc.slot (arm.field "argument_type" F)) none))
         Fields (set mg.*fields* (if (= Shape none) none (rc.alloc-params (hd Shape) BorrowFlags)))
         Scope (set mg.*capture-slots* (map (/. C [(hd C) (rc.slot (hd (tl C)))]) Captures))
         BaseRoots (value mg.*roots*)
         BaseWords (value mg.*words*)
         BaseRegs (value rc.*regs*)
         BaseORegs (value rc.*oregs*)
         InitEnv (if (= Shape none) [[(arm.field "parameter_id" F) Arg] | Scope] Fields)
         RawBody (if (= Shape none) (arm.field "body" F) (mg.nth 1 Shape))
         SunkBody (if IsLambda (hp.sink (arm.field "body" F))
                      (mg.optional Name (value hp.*opt-bodies*) (hp.sink RawBody)))
         RcBody (pc.lower F SunkBody BorrowedVars (and (= Shape none) (not IsLambda)))
         UseTrmc (and (not IsLambda) (and (not (= Shape none)) (and (not (value mg.*tasks*))
                      (and (not (value rc.*unbox2*)) (and (= Key none) (rc.has-trmc? Name RcBody))))))
         TrmcFn (set rc.*fn-name* Name)
         TrmcAcc (set rc.*trmc-acc* (if UseTrmc (rc.slot ["Tuple"]) none))
         TrmcHole (set rc.*trmc-hole* (if UseTrmc (rc.slot-scalar "I64") none))
         Guarded (if (and (= Key none) (not UseTrmc)) (hp.unique-loop-param Name (if (= Shape none) none (hd Shape)) RcBody) none)
         \\ Emit standard Perceus body into buffer
         P1 (set rc.*prefix* "")
         U1 (set rc.*known-unique* [])
         N1 (set rc.*nonnull-toks* [])
         B1 (set arm.*buffer* [])
         DropUnused (rc.drop-env-not-in InitEnv (pc.free RcBody) [])
         Tail1 (rc.tail RcBody InitEnv BorrowedVars)
         Body (reverse (value arm.*buffer*))
         \\ If hot-loop uniqueness guard applies, also emit fast uniqueness-guarded loop body!
         FastBody (if (= Guarded none) []
                      (let P2 (set rc.*prefix* "F")
                           U2 (set rc.*known-unique* [(hd Guarded)])
                           N2 (set rc.*nonnull-toks* [])
                           R2 (set mg.*roots* BaseRoots)
                           W2 (set mg.*words* BaseWords)
                           G2 (set rc.*regs* BaseRegs)
                           O2 (set rc.*oregs* BaseORegs)
                           B2 (set arm.*buffer* [])
                           DU2 (rc.drop-env-not-in InitEnv (pc.free RcBody) [])
                           T2 (rc.tail RcBody InitEnv BorrowedVars)
                           FB (reverse (value arm.*buffer*))
                        FB))
         Reset (set arm.*buffer* none)
         \\ Frame ownership check on the lines just emitted (ownership.shen).
         OwnFull (map (/. B (hd (tl B))) InitEnv)
         OwnExempt (if UseTrmc [(value rc.*trmc-acc*)] [])
         Own1 (own.check-function Id Name Body OwnFull OwnExempt (value mg.*peak*) (value rc.*oreg-peak*))
         Own2 (if (= FastBody []) skip
                  (own.check-function Id Name FastBody OwnFull OwnExempt (value mg.*peak*) (value rc.*oreg-peak*)))
         Linked (set mg.*link* (and (value mg.*tasks*) (> (value mg.*peak*) 0)))
         Size (+ 48 (* 16 (rc.reg-pairs (value rc.*reg-peak*))) (* 8 (+ (value mg.*peak*) (value mg.*word-peak*))))
         FrameCheck (if (> Size (mg.limit "max_managed_frame_bytes"))
                       (mg.reject Id (make-string "Managed stack frame needs ~A bytes, exceeding the limit of ~A"
                                     Size (mg.limit "max_managed_frame_bytes"))) skip)
      (do (mg.export Name (value mg.*exports*))
          (if (= Entry Name)
              (if (value mg.*tasks*) (mg.task-entry F) (arm.line (cn (value arm.*entry*) ":"))) skip)
          (arm.line (cn Label ":"))
          (if (= Shape none) skip
              (do (mg.unbox Fields 0)
                  (arm.lines ["stp x29, x30, [sp, #-16]!"
                              "stp x8, x9, [sp, #-16]!" "stp x10, x11, [sp, #-16]!"
                              "stp x12, x13, [sp, #-16]!" "stp x14, x15, [sp, #-16]!"
                              (make-string "mov x1, #~A" (rc.mask (map (/. C (hd (tl C))) Fields)))])
                  (mg.runtime "split_drop")
                  (arm.lines ["ldp x14, x15, [sp], #16" "ldp x12, x13, [sp], #16"
                              "ldp x10, x11, [sp], #16" "ldp x8, x9, [sp], #16"])
                  (if (rc.any-true? BorrowFlags)
                      (do (arm.lines ["stp x14, x15, [sp, #-16]!" "stp x12, x13, [sp, #-16]!"
                                      "stp x10, x11, [sp, #-16]!" "stp x8, x9, [sp, #-16]!"])
                          (arm.line (make-string "bl Ldirect~A" Id))
                          (arm.line "stp x0, x1, [sp, #-16]!")
                          (rc.drop-boxed-borrowed BorrowFlags 0)
                          (arm.lines ["ldp x0, x1, [sp], #16"
                                      "add sp, sp, #64" "ldp x29, x30, [sp], #16" "ret"]))
                      (arm.line "ldp x29, x30, [sp], #16"))
                  (arm.line (make-string "Ldirect~A:" Id))))
          (if (and (cons? BorrowFlags) (hd BorrowFlags)) (scan.propose F Shape) skip)
          (rc.frame (value mg.*peak*) (value mg.*word-peak*) (value rc.*reg-peak*) IsLambda)
          (if UseTrmc (rc.access "str" "xzr" (value rc.*trmc-hole*)) skip)
          (if (= Guarded none)
              (do (if (value mg.*loops*) (arm.line (make-string "Lbody~A:" Id)) skip)
                  (rc.emit-body Body))
              (let GSlot (arm.lookup (hd Guarded) InitEnv)
                (do (arm.line (make-string "Lguard~A:" Id))
                    (rc.access "ldr" "x0" GSlot)
                    (arm.lines [(cn "cbz x0, Lbody" Id) "ldr w2, [x0, #0]" "cmp w2, #1" (cn "b.ne Lbody" Id)])
                    (arm.line (make-string "FLbody~A:" Id))
                    (rc.emit-body FastBody)
                    (arm.line (make-string "Lbody~A:" Id))
                    (rc.emit-body Body))))
          (arm.line (cn Epilogue ":")) (rc.emit-pop-frame) (arm.line "ret")
          (rc.emit-unwind Id (value mg.*peak*))
          (if (value mg.*loops*)
              (do (arm.line (make-string "Lrepeat~A:" Id))
                  (rc.incoming Fields 0)
                  (arm.line (cn (if (= Guarded none) "b Lbody" "b Lguard") Id))
                  (if (= Guarded none) skip
                      (do (arm.line (make-string "FLrepeat~A:" Id))
                          (rc.incoming Fields 0)
                          (arm.line (cn "b Lguard" Id)))))
              skip))))

(define rc.emit-lambdas
  [] -> done
  [[F Cs Label] | Rest] ->
    (do (set mg.*lambdas* Rest)
        (rc.emit-function F none Cs Label true)
        (rc.emit-lambdas (value mg.*lambdas*))))
