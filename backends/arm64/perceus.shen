\\ Perceus ownership, liveness, and hollow-reuse-token analysis for ARM64.
\\ Transforms validated Fenrir artifact expressions into Perceus-annotated IR
\\ before ARM64 assembly emission when FENRIR_MEMORY=rc.
\\
\\ Core invariants:
\\ 1. Every expression evaluates to an OWNED reference (+1 RC for heap objects,
\\    no-op for scalars and rc==0 static image literals).
\\ 2. Every function parameter starts OWNED in its scope.
\\ 3. A match scrutinee S that is dead after the match and dead in an arm body
\\    is consumed via fen_split_reuse (if paired with construct-reuse) or
\\    fen_split_drop (otherwise), stealing used pointer fields without bumping
\\    their refcounts so nested updates preserve rc==1 on children.
\\ 4. Hollow reuse tokens have pointer_mask==0 and live in x19, so any checked
\\    arithmetic or effect trap unwinds and frees the token with zero leaks.

(define pc.union
  [] Ys -> Ys
  [X | Xs] Ys -> (if (element? X Ys) (pc.union Xs Ys) [X | (pc.union Xs Ys)]))

(define pc.diff
  [] _ -> []
  [X | Xs] Ys -> (if (element? X Ys) (pc.diff Xs Ys) [X | (pc.diff Xs Ys)]))

(define pc.remove
  _ [] -> []
  X [X | Xs] -> (pc.remove X Xs)
  X [Y | Xs] -> [Y | (pc.remove X Xs)])

(define pc.free-list
  [] -> []
  [E | Es] -> (pc.union (pc.free E) (pc.free-list Es)))

(define pc.free-arms
  [] -> []
  [[_ Vs Body] | Arms] -> (pc.union (pc.diff (pc.free Body) Vs) (pc.free-arms Arms))
  [[_ Vs Body _ _] | Arms] -> (pc.union (pc.diff (pc.free Body) Vs) (pc.free-arms Arms)))

(define pc.free-clauses
  [] -> []
  [[_ V Body] | Cs] -> (pc.union (pc.remove V (pc.free Body)) (pc.free-clauses Cs))
  [[_ V K Body] | Cs] -> (pc.union (pc.remove V (pc.remove K (pc.free Body))) (pc.free-clauses Cs)))

(define pc.free
  ["var" _ V] -> [V]
  ["int" _ _] -> []
  ["bool" _ _] -> []
  ["unit" _] -> []
  ["bytes" _ _] -> []
  ["yield" _] -> []
  ["now" _] -> []
  ["channel" _ _ _] -> []
  ["let" _ V E Body] -> (pc.union (pc.free E) (pc.remove V (pc.free Body)))
  ["let-unbox2" _ V0 V1 _ Arg Body] -> (pc.union (pc.free Arg) (pc.remove V0 (pc.remove V1 (pc.free Body))))
  ["if" _ C Y N] -> (pc.union (pc.free C) (pc.union (pc.free Y) (pc.free N)))
  ["match" _ E | Arms] -> (pc.union (pc.free E) (pc.free-arms Arms))
  ["match-rc" _ _ E | Arms] -> (pc.union (pc.free E) (pc.free-arms Arms))
  ["tuple" _ | Es] -> (pc.free-list Es)
  ["construct" _ _ _ | Es] -> (pc.free-list Es)
  ["construct-reuse" _ Tok _ _ | Es] -> (pc.union [Tok] (pc.free-list Es))
  ["project" _ E _] -> (pc.free E)
  ["prim" _ _ A] -> (pc.free A)
  ["prim" _ _ A B] -> (pc.union (pc.free A) (pc.free B))
  ["call" _ _ Arg] -> (pc.free Arg)
  ["apply" _ F A] -> (pc.union (pc.free F) (pc.free A))
  ["lambda" _ Param _ _ _ _ Body] -> (pc.remove Param (pc.free Body))
  ["emit" _ _ E] -> (pc.free E)
  ["perform" _ _ _ E] -> (pc.free E)
  ["handle" _ _ Cs Body] -> (pc.union (pc.free-clauses Cs) (pc.free Body))
  ["resume" _ K E] -> (pc.union [K] (pc.free E))
  ["discontinue" _ K] -> [K]
  ["scope" _ E] -> (pc.free E)
  ["spawn" _ E] -> (pc.free E)
  ["await" _ E] -> (pc.free E)
  ["cancel" _ E] -> (pc.free E)
  ["close" _ E] -> (pc.free E)
  ["sleep" _ E] -> (pc.free E)
  ["receive" _ E] -> (pc.free E)
  ["send" _ Ch E] -> (pc.union (pc.free Ch) (pc.free E))
  _ -> [])

(define pc.live?
  V E -> (element? V (pc.free E)))

(define pc.pow2
  0 -> 1
  N -> (* 2 (pc.pow2 (- N 1))))

\\ Compute bitmask of pointer fields in Vs that are actually free in Body.
(define pc.used-field-mask
  [] [] _ _ -> 0
  [V | Vs] [T | Ts] Body I ->
    (+ (if (and (mg.pointer? T) (pc.live? V Body)) (pc.pow2 I) 0)
       (pc.used-field-mask Vs Ts Body (+ I 1)))
  _ _ _ _ -> 0)

(define pc.size-class
  N -> (if (<= N 2) 0 (if (<= N 4) 1 (if (= N 5) 2 3))))

(define pc.size-class-bytes
  0 -> 24 1 -> 40 2 -> 48 3 -> 72)

(define pc.size-class-fields
  0 -> 2 1 -> 4 2 -> 5 3 -> 8)

\\ Pair a hollow reuse token Tok (of size class SC) with a non-nullary construct
\\ of the same size class in tail position (or inside let/if tail branches).
\\ Returns [true Rewritten] or [false Body].
(define pc.pair-reuse
  Tok SC ["construct-reuse" Id Tok2 T Name | Es] ->
    (let Paired (pc.pair-reuse-list Tok SC Es)
      (if (hd Paired)
          [true ["construct-reuse" Id Tok2 T Name | (hd (tl Paired))]]
          [false ["construct-reuse" Id Tok2 T Name | Es]]))
  Tok SC ["construct" Id T Name | Es] ->
    (if (and (> (length Es) 0) (= (pc.size-class (length Es)) SC))
        [true ["construct-reuse" Id Tok T Name | Es]]
        (let Paired (pc.pair-reuse-list Tok SC Es)
          (if (hd Paired)
              [true ["construct" Id T Name | (hd (tl Paired))]]
              [false ["construct" Id T Name | Es]])))
  Tok SC ["let" Id V E Body] ->
    (let Paired (pc.pair-reuse Tok SC Body)
      (if (hd Paired)
          [true ["let" Id V E (hd (tl Paired))]]
          [false ["let" Id V E Body]]))
  Tok SC ["let-unbox2" Id V0 V1 Name Arg Body] ->
    (let Paired (pc.pair-reuse Tok SC Body)
      (if (hd Paired)
          [true ["let-unbox2" Id V0 V1 Name Arg (hd (tl Paired))]]
          [false ["let-unbox2" Id V0 V1 Name Arg Body]]))
  Tok SC ["if" Id C Y N] ->
    (let PY (pc.pair-reuse Tok SC Y)
         PN (pc.pair-reuse Tok SC N)
      (if (or (hd PY) (hd PN))
          [true ["if" Id C (hd (tl PY)) (hd (tl PN))]]
          [false ["if" Id C Y N]]))
  Tok SC ["match" Id E Arms] ->
    (let Paired (pc.pair-reuse-arms Tok SC Arms)
      (if (hd Paired)
          [true ["match" Id E (hd (tl Paired))]]
          [false ["match" Id E Arms]]))
  Tok SC ["match-rc" Id Consumed E | Arms] ->
    (let Paired (pc.pair-reuse-arms-rc Tok SC Arms)
      (if (hd Paired)
          [true ["match-rc" Id Consumed E | (hd (tl Paired))]]
          [false ["match-rc" Id Consumed E | Arms]]))
  _ _ Body -> [false Body])

(define pc.pair-reuse-list
  _ _ [] -> [false []]
  Tok SC [E | Es] ->
    (let P1 (pc.pair-reuse Tok SC E)
      (if (hd P1)
          [true [(hd (tl P1)) | Es]]
          (let PR (pc.pair-reuse-list Tok SC Es)
            [(hd PR) [E | (hd (tl PR))]]))))

(define pc.pair-reuse-arms
  _ _ [] -> [false []]
  Tok SC [[Ctor Vs Body] | Rest] ->
    (let P1 (pc.pair-reuse Tok SC Body)
         PR (pc.pair-reuse-arms Tok SC Rest)
      [(or (hd P1) (hd PR)) [[Ctor Vs (hd (tl P1))] | (hd (tl PR))]]))

(define pc.pair-reuse-arms-rc
  _ _ [] -> [false []]
  Tok SC [[Ctor Vs Body Mode Tok2] | Rest] ->
    (let P1 (pc.pair-reuse Tok SC Body)
         PR (pc.pair-reuse-arms-rc Tok SC Rest)
      [(or (hd P1) (hd PR)) [[Ctor Vs (hd (tl P1)) Mode Tok2] | (hd (tl PR))]]))

(define pc.rewrite-list
  [] _ -> []
  [E | Es] Live ->
    (let After (pc.union (pc.free-list Es) Live)
      [(pc.rewrite-with E After) | (pc.rewrite-list Es Live)]))

(define pc.rewrite-clauses
  [] _ -> []
  [[Op V Body] | Cs] Live ->
    [[Op V (pc.rewrite-with Body [])] | (pc.rewrite-clauses Cs Live)]
  [[Op V K Body] | Cs] Live ->
    [[Op V K (pc.rewrite-with Body [])] | (pc.rewrite-clauses Cs Live)])

\\ Annotate each match arm as [Name Vs Body Mode TokVar] where:
\\   Mode = reuse  -> scrutinee is consumed via fen_split_reuse into TokVar
\\   Mode = drop   -> scrutinee is consumed via fen_split_drop (no token)
\\   Mode = keep   -> scrutinee remains live; arm dups used pointer fields
(define pc.rewrite-arms
  _ _ [] _ _ -> []
  Id S [[Name Vs Body] | Arms] Consumed Live ->
    (let PrevB (value pc.*borrowed*)
         IsBorrowed (and (not Consumed) (element? S PrevB))
         SetB (if IsBorrowed (set pc.*borrowed* (pc.union Vs PrevB)) skip)
         Body1 (pc.rewrite-with Body (if IsBorrowed (pc.union Vs Live) Live))
         RestB (set pc.*borrowed* PrevB)
         DeadInArm (and Consumed (or (= S "") (not (pc.live? S Body1))))
         Tok (make-string "__tok~A_~A" Id Name)
         Paired (if (and (value pc.*pair*) (and DeadInArm (> (length Vs) 0)))
                    (pc.pair-reuse Tok (pc.size-class (length Vs)) Body1)
                    [false Body1])
         Arm (if (hd Paired)
                 [Name Vs (hd (tl Paired)) reuse Tok]
                 (if DeadInArm
                     [Name Vs Body1 drop ""]
                     (if IsBorrowed
                         [Name Vs Body1 borrow ""]
                         [Name Vs Body1 keep ""])))
      [Arm | (pc.rewrite-arms Id S Arms Consumed Live)]))

(define pc.rewrite-with
  ["let" Id V E Body] Live ->
    (let After (pc.union (pc.remove V (pc.free Body)) Live)
      ["let" Id V (pc.rewrite-with E After) (pc.rewrite-with Body Live)])
  ["let-unbox2" Id V0 V1 Name Arg Body] Live ->
    (let After (pc.union (pc.remove V0 (pc.remove V1 (pc.free Body))) Live)
      ["let-unbox2" Id V0 V1 Name (pc.rewrite-with Arg After) (pc.rewrite-with Body Live)])
  ["if" Id C Y N] Live ->
    (let AfterC (pc.union (pc.free Y) (pc.union (pc.free N) Live))
      ["if" Id (pc.rewrite-with C AfterC) (pc.rewrite-with Y Live) (pc.rewrite-with N Live)])
  ["match" Id ["var" VId S] | Arms] Live ->
    (let Consumed (not (element? S Live))
      ["match-rc" Id Consumed ["var" VId S] | (pc.rewrite-arms Id S Arms Consumed Live)])
  ["match" Id E | Arms] Live ->
    (let AfterE (pc.union (pc.free-arms Arms) Live)
      ["match-rc" Id true (pc.rewrite-with E AfterE) | (pc.rewrite-arms Id "" Arms true Live)])
  ["tuple" Id | Es] Live -> ["tuple" Id | (pc.rewrite-list Es Live)]
  ["construct" Id T Name | Es] Live -> ["construct" Id T Name | (pc.rewrite-list Es Live)]
  ["project" Id E I] Live -> ["project" Id (pc.rewrite-with E Live) I]
  ["prim" Id Op A] Live -> ["prim" Id Op (pc.rewrite-with A Live)]
  ["prim" Id Op A B] Live ->
    ["prim" Id Op (pc.rewrite-with A (pc.union (pc.free B) Live)) (pc.rewrite-with B Live)]
  ["call" Id Name Arg] Live -> ["call" Id Name (pc.rewrite-with Arg Live)]
  ["apply" Id F A] Live ->
    ["apply" Id (pc.rewrite-with F (pc.union (pc.free A) Live)) (pc.rewrite-with A Live)]
  ["lambda" Id Param Arg Res Eff Capt Body] _ ->
    ["lambda" Id Param Arg Res Eff Capt (pc.rewrite-with Body [])]
  ["emit" Id Name E] Live -> ["emit" Id Name (pc.rewrite-with E Live)]
  ["perform" Id Eff Op E] Live -> ["perform" Id Eff Op (pc.rewrite-with E Live)]
  ["handle" Id Eff Cs Body] Live ->
    ["handle" Id Eff (pc.rewrite-clauses Cs Live) (pc.rewrite-with Body Live)]
  ["resume" Id K E] Live -> ["resume" Id K (pc.rewrite-with E Live)]
  ["scope" Id E] Live -> ["scope" Id (pc.rewrite-with E Live)]
  ["spawn" Id E] Live -> ["spawn" Id (pc.rewrite-with E Live)]
  ["await" Id E] Live -> ["await" Id (pc.rewrite-with E Live)]
  ["cancel" Id E] Live -> ["cancel" Id (pc.rewrite-with E Live)]
  ["close" Id E] Live -> ["close" Id (pc.rewrite-with E Live)]
  ["sleep" Id E] Live -> ["sleep" Id (pc.rewrite-with E Live)]
  ["receive" Id E] Live -> ["receive" Id (pc.rewrite-with E Live)]
  ["send" Id Ch E] Live ->
    ["send" Id (pc.rewrite-with Ch (pc.union (pc.free E) Live)) (pc.rewrite-with E Live)]
  E _ -> E)

(define pc.rewrite
  E -> (pc.rewrite-with E []))

\\ ============================================================================
\\ Perceus Borrow Inference (fixed-point over direct-call Ldirect functions)
\\ ============================================================================
\\ A pointer parameter P of an unpacked direct-call function F can be BORROWED
\\ if F never:
\\ - returns P directly,
\\ - stores P in a constructor, tuple, or closure capture,
\\ - passes P to a non-direct call, apply, perform, send, spawn, or an owned
\\   parameter position of a direct call,
\\ - consumes P via construct-reuse (reuse requires owned rc==1!).
\\
\\ Borrowed parameters stay out of x19 (no unwind drop, no dup at call site,
\\ no drop in callee, and match arms on borrowed vars use keep mode).

(define pc.borrow-entry
  Name [[Name Flags] | _] -> Flags
  Name [_ | Rest] -> (pc.borrow-entry Name Rest)
  _ [] -> [])

(define pc.param-borrowed?
  Name I Table ->
    (let Flags (pc.borrow-entry Name Table)
      (if (< I (length Flags)) (mg.nth I Flags) false)))

(define pc.escaping-list?
  _ [] _ -> false
  P [E | Es] Table -> (or (pc.escapes? P E Table false) (pc.escaping-list? P Es Table)))

(define pc.escaping-direct-args?
  _ _ [] _ _ -> false
  P Callee [E | Es] I Table ->
    (let ArgEscapes (if (pc.param-borrowed? Callee I Table)
                        (pc.escapes? P E Table false)
                        (or (pc.live? P E) (pc.escapes? P E Table true)))
      (or ArgEscapes (pc.escaping-direct-args? P Callee Es (+ I 1) Table))))

(define pc.escaping-arms?
  _ [] _ _ -> false
  P [[_ Vs Body] | Arms] Table Tail ->
    (or (if (element? P Vs) false (pc.escapes? P Body Table Tail))
        (pc.escaping-arms? P Arms Table Tail)))

(define pc.escaping-clauses?
  _ [] _ -> false
  P [[_ V Body] | Cs] Table ->
    (or (if (= P V) false (pc.live? P Body)) (pc.escaping-clauses? P Cs Table))
  P [[_ V K Body] | Cs] Table ->
    (or (if (or (= P V) (= P K)) false (pc.live? P Body)) (pc.escaping-clauses? P Cs Table)))

\\ Check if variable P escapes (needs ownership) anywhere in E under current Table.
\\ Tail=true means E's value is returned from the function.
(define pc.escapes?
  P ["var" _ P] _ Tail -> Tail
  P ["let" _ P E _] Table _ -> (pc.escapes? P E Table false)
  P ["let" _ V E Body] Table Tail ->
    (or (pc.escapes? P E Table true) (pc.escapes? P Body Table Tail))
  P ["let-unbox2" _ V0 V1 Name Arg Body] Table Tail ->
    (or (pc.escaping-direct-args? P Name (tl (tl Arg)) 0 Table)
        (if (or (= P V0) (= P V1)) false (pc.escapes? P Body Table Tail)))
  P ["if" _ C Y N] Table Tail ->
    (or (pc.escapes? P C Table false)
        (or (pc.escapes? P Y Table Tail) (pc.escapes? P N Table Tail)))
  \\ If P is matched and an arm rebuilds a constructor (reuse candidate), keep P owned!
  P ["match" _ ["var" _ P] | Arms] Table Tail ->
    (or (pc.arms-have-construct? Arms) (pc.escaping-arms? P Arms Table Tail))
  P ["match" _ E | Arms] Table Tail ->
    (or (pc.escapes? P E Table false) (pc.escaping-arms? P Arms Table Tail))
  P ["tuple" _ | Es] _ _ -> (pc.live-in-list? P Es)
  P ["construct" _ _ _ | Es] _ _ -> (pc.live-in-list? P Es)
  P ["project" _ ["var" _ P] _] _ Tail -> Tail
  P ["project" _ E _] Table _ -> (pc.escapes? P E Table false)
  P ["prim" _ "bytes_length" E] Table _ -> (pc.escapes? P E Table false)
  P ["prim" _ "bytes_index" A B] Table _ -> (or (pc.escapes? P A Table false) (pc.escapes? P B Table false))
  P ["prim" _ "bytes_concat" A B] Table _ -> (or (pc.escapes? P A Table false) (pc.escapes? P B Table false))
  P ["prim" _ "eq" A B] Table _ -> (or (pc.escapes? P A Table false) (pc.escapes? P B Table false))
  P ["prim" _ _ A] Table _ -> (pc.escapes? P A Table false)
  P ["prim" _ _ A B] Table _ -> (or (pc.escapes? P A Table false) (pc.escapes? P B Table false))
  P ["call" _ Name ["tuple" _ | Es]] Table _ ->
    (pc.escaping-direct-args? P Name Es 0 Table)
    where (mg.direct Name ["tuple" "" | Es])
  P ["call" _ _ Arg] _ _ -> (pc.live? P Arg)
  P ["apply" _ F A] _ _ -> (or (pc.live? P F) (pc.live? P A))
  P ["lambda" _ Param _ _ _ _ Body] _ _ -> (if (= P Param) false (pc.live? P Body))
  P ["emit" _ _ E] Table _ -> (pc.escapes? P E Table false)
  P ["perform" _ _ _ E] _ _ -> (pc.live? P E)
  P ["handle" _ _ Cs Body] Table Tail ->
    (or (pc.escaping-clauses? P Cs Table) (pc.escapes? P Body Table Tail))
  P ["resume" _ _ E] _ _ -> (pc.live? P E)
  P ["scope" _ E] Table Tail -> (pc.escapes? P E Table Tail)
  P ["spawn" _ E] _ _ -> (pc.live? P E)
  P ["await" _ E] Table _ -> (pc.escapes? P E Table false)
  P ["cancel" _ E] Table _ -> (pc.escapes? P E Table false)
  P ["close" _ E] Table _ -> (pc.escapes? P E Table false)
  P ["sleep" _ E] Table _ -> (pc.escapes? P E Table false)
  P ["receive" _ E] Table _ -> (pc.escapes? P E Table false)
  P ["send" _ Ch E] _ _ -> (or (pc.live? P Ch) (pc.live? P E))
  _ _ _ _ -> false)

(define pc.live-in-list?
  _ [] -> false
  P [E | Es] -> (or (pc.live? P E) (pc.live-in-list? P Es)))

(define pc.arms-have-construct?
  [] -> false
  [[_ _ Body] | Arms] -> (or (pc.tail-construct? Body) (pc.arms-have-construct? Arms)))

(define pc.tail-construct?
  ["construct" _ _ _ | Es] -> (> (length Es) 0)
  ["let" _ _ _ Body] -> (pc.tail-construct? Body)
  ["let-unbox2" _ _ _ _ _ Body] -> (pc.tail-construct? Body)
  ["if" _ _ Y N] -> (and (pc.tail-construct? Y) (pc.tail-construct? N))
  _ -> false)

(define pc.init-borrow-flags
  [] -> []
  [[_ T] | Rest] -> [(mg.pointer? T) | (pc.init-borrow-flags Rest)])

(define pc.init-borrows
  [] -> []
  [F | Fs] ->
    (let Name (arm.field "name" F)
         Shape (mg.optional Name (value mg.*shapes*) none)
         Flags (if (= Shape none) [] (pc.init-borrow-flags (hd Shape)))
      [[Name Flags] | (pc.init-borrows Fs)]))

(define pc.tail-call-needs-own?
  Name Idx ["if" _ _ Yes No] Borrowed ->
    (or (pc.tail-call-needs-own? Name Idx Yes Borrowed)
        (pc.tail-call-needs-own? Name Idx No Borrowed))
  Name Idx ["let" _ _ _ Body] Borrowed ->
    (pc.tail-call-needs-own? Name Idx Body Borrowed)
  Name Idx ["match" _ E | Arms] Borrowed ->
    (let SubBorrowed (and (= (hd E) "var") (element? (mg.nth 2 E) Borrowed))
      (pc.tail-arms-need-own? Name Idx Arms SubBorrowed Borrowed))
  Name Idx ["call" _ Name ["tuple" _ | Args]] Borrowed ->
    (let Arg (mg.nth Idx Args)
      (if (= (hd Arg) "var")
          (not (element? (mg.nth 2 Arg) Borrowed))
          true))
  Name 0 ["call" _ Name Arg] Borrowed ->
    (if (= (hd Arg) "var")
        (not (element? (mg.nth 2 Arg) Borrowed))
        true)
  _ _ _ _ -> false)

(define pc.tail-arms-need-own?
  _ _ [] _ _ -> false
  Name Idx [[_ Vs Body] | Arms] SubBorrowed Borrowed ->
    (let ArmBorrowed (if SubBorrowed (pc.union Vs Borrowed) Borrowed)
      (or (pc.tail-call-needs-own? Name Idx Body ArmBorrowed)
          (pc.tail-arms-need-own? Name Idx Arms SubBorrowed Borrowed))))

(define pc.borrowed-param-names
  [] _ -> []
  _ [] -> []
  [[P _] | Ps] [true | Fs] -> [P | (pc.borrowed-param-names Ps Fs)]
  [_ | Ps] [false | Fs] -> (pc.borrowed-param-names Ps Fs))

(define pc.any-tail-call-needs-own?
  [] _ _ _ -> false
  [F | Fs] TargetName Idx Table ->
    (let FName (arm.field "name" F)
         Shape (mg.optional FName (value mg.*shapes*) none)
      (if (= Shape none)
          (pc.any-tail-call-needs-own? Fs TargetName Idx Table)
          (let FParams (hd Shape)
               FFlags (pc.borrow-entry FName Table)
               FBorrowed (pc.borrowed-param-names FParams FFlags)
               FBody (mg.optional FName (value hp.*opt-bodies*) (hp.sink (mg.nth 1 Shape)))
            (if (pc.tail-call-needs-own? TargetName Idx FBody FBorrowed)
                true
                (pc.any-tail-call-needs-own? Fs TargetName Idx Table))))))

(define pc.refine-flags
  [] [] _ _ _ _ _ -> []
  [[V _] | Params] [true | Flags] Body Table Name Idx AllFs ->
    [(and (not (pc.escapes? V Body Table true))
          (not (pc.any-tail-call-needs-own? AllFs Name Idx Table)))
     | (pc.refine-flags Params Flags Body Table Name (+ Idx 1) AllFs)]
  [_ | Params] [false | Flags] Body Table Name Idx AllFs ->
    [false | (pc.refine-flags Params Flags Body Table Name (+ Idx 1) AllFs)])

(define pc.refine-borrows
  [] _ _ -> []
  [F | Fs] Table AllFs ->
    (let Name (arm.field "name" F)
         Shape (mg.optional Name (value mg.*shapes*) none)
         OldFlags (pc.borrow-entry Name Table)
         NewFlags (if (= Shape none) []
                      (let Params (hd Shape)
                        (pc.refine-flags Params OldFlags (mg.optional Name (value hp.*opt-bodies*) (hp.sink (mg.nth 1 Shape))) Table Name 0 AllFs)))
      [[Name NewFlags] | (pc.refine-borrows Fs Table AllFs)]))

(define pc.fixpoint-borrows
  Fs Table ->
    (let Next (pc.refine-borrows Fs Table Fs)
      (if (= Next Table) Table (pc.fixpoint-borrows Fs Next))))

(define pc.infer-borrows
  Fs -> (pc.fixpoint-borrows Fs (pc.init-borrows Fs)))

\\ Rewrite entry that respects borrowed variables (never marks borrowed vars consumed).
(define pc.rewrite-borrowed
  E Borrowed ->
    (let Set (set pc.*borrowed* Borrowed)
         Res (pc.rewrite-with E Borrowed)
         Clr (set pc.*borrowed* [])
      Res))

\\ Opt-in translation validation. Limit the experiment to unboxed-free
\\ functions with an owned argument, consumed through a chain of matches.
\\ Keep legacy lowering separate. No other reuse is enabled in either arm
\\ of the paired experiment.
(define pc.chain?
  ["match" _ ["var" _ _] [_ _ Body]] -> (pc.chain? Body)
  ["construct" | _] -> true
  _ -> false)

(define pc.wire
  [] -> []
  [X | Xs] -> [(pc.wire X) | (map (function pc.wire) Xs)]
  S -> S where (string? S)
  X -> (str X))

(define pc.lower
  F Raw Borrowed Simple ->
    (let Path (value pc.*reuse-path*)
         Candidate (and Simple
                        (and (= Borrowed [])
                             (and (not (element? Path ["legacy" "ordinary"]))
                                  (and (= (arm.field "body" F) Raw)
                                       (and (= (hd Raw) "match") (pc.chain? Raw))))))
         Allow (set pc.*pair* (or Candidate (= Path "legacy")))
         Body (pc.rewrite-borrowed Raw Borrowed)
         Record (if Candidate
                    (set pc.*records* [[(arm.field "id" F) (pc.wire Body)] | (value pc.*records*)])
                    skip)
      Body))
