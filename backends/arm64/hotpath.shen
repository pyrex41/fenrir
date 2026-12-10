\\ Generic hot-path optimization pass (Phase 3) for Perceus RC on ARM64.
\\ 1. Generic allocation sinking: eliminates non-escaping let-bound
\\    constructors, tuples, and case-of-case matches before RC codegen.
\\ 2. Hot-loop uniqueness guard analysis: identifies self-tail-recursive
\\    loop-carried owned parameters suitable for entry-hoisted rc==1 guards
\\    and branchless in-place fast loops.

(define hp.find-arm
  Name [[Name Vs Body] | _] -> [Vs Body]
  Name [_ | Arms] -> (hp.find-arm Name Arms)
  _ [] -> none)

(define hp.bind-lets
  _ [] [] Body -> Body
  Id [V | Vs] [E | Es] Body -> ["let" Id V E (hp.bind-lets Id Vs Es Body)])

\\ Check if variable X appears ONLY as the subject of (project (var _ X) I).
(define hp.project-only-list?
  _ [] -> true
  X [E | Es] -> (and (hp.project-only? X E) (hp.project-only-list? X Es)))

(define hp.project-only-arms?
  _ [] -> true
  X [[_ Vs Body] | Arms] ->
    (and (if (element? X Vs) true (hp.project-only? X Body)) (hp.project-only-arms? X Arms)))

(define hp.project-only?
  X ["project" _ ["var" _ X] _] -> true
  X ["var" _ X] -> false
  X ["let" _ X E _] -> (hp.project-only? X E)
  X ["let" _ _ E Body] -> (and (hp.project-only? X E) (hp.project-only? X Body))
  X ["if" _ C Y N] -> (and (hp.project-only? X C) (and (hp.project-only? X Y) (hp.project-only? X N)))
  X ["match" _ E | Arms] -> (and (hp.project-only? X E) (hp.project-only-arms? X Arms))
  X ["tuple" _ | Es] -> (hp.project-only-list? X Es)
  X ["construct" _ _ _ | Es] -> (hp.project-only-list? X Es)
  X ["project" _ E _] -> (hp.project-only? X E)
  X ["prim" _ _ A] -> (hp.project-only? X A)
  X ["prim" _ _ A B] -> (and (hp.project-only? X A) (hp.project-only? X B))
  X ["call" _ _ Arg] -> (hp.project-only? X Arg)
  X ["apply" _ F A] -> (and (hp.project-only? X F) (hp.project-only? X A))
  X ["lambda" _ Param _ _ _ _ Body] -> (if (= X Param) true (not (pc.live? X Body)))
  X ["emit" _ _ E] -> (hp.project-only? X E)
  X ["perform" _ _ _ E] -> (hp.project-only? X E)
  X ["scope" _ E] -> (hp.project-only? X E)
  X ["spawn" _ E] -> (hp.project-only? X E)
  X ["await" _ E] -> (hp.project-only? X E)
  X ["cancel" _ E] -> (hp.project-only? X E)
  X ["close" _ E] -> (hp.project-only? X E)
  X ["sleep" _ E] -> (hp.project-only? X E)
  X ["receive" _ E] -> (hp.project-only? X E)
  X ["send" _ Ch E] -> (and (hp.project-only? X Ch) (hp.project-only? X E))
  X ["resume" _ _ E] -> (hp.project-only? X E)
  X ["handle" _ _ _ _] -> false
  _ _ -> true)

(define hp.field-names
  _ [] _ -> []
  Id [_ | Es] I -> [(make-string "__hp~A_~A" Id I) | (hp.field-names Id Es (+ I 1))])

(define hp.subst-proj-list
  _ _ [] -> []
  X Names [E | Es] -> [(hp.subst-proj X Names E) | (hp.subst-proj-list X Names Es)])

(define hp.subst-proj-arms
  _ _ [] -> []
  X Names [[Name Vs Body] | Arms] ->
    [[Name Vs (if (element? X Vs) Body (hp.subst-proj X Names Body))] | (hp.subst-proj-arms X Names Arms)])

(define hp.subst-proj
  X Names ["project" PId ["var" _ X] Index] -> ["var" PId (mg.nth (mg.index Index 0) Names)]
  X Names ["let" Id X E Body] -> ["let" Id X (hp.subst-proj X Names E) Body]
  X Names ["let" Id V E Body] -> ["let" Id V (hp.subst-proj X Names E) (hp.subst-proj X Names Body)]
  X Names ["if" Id C Y N] -> ["if" Id (hp.subst-proj X Names C) (hp.subst-proj X Names Y) (hp.subst-proj X Names N)]
  X Names ["match" Id E | Arms] -> ["match" Id (hp.subst-proj X Names E) | (hp.subst-proj-arms X Names Arms)]
  X Names ["tuple" Id | Es] -> ["tuple" Id | (hp.subst-proj-list X Names Es)]
  X Names ["construct" Id T Name | Es] -> ["construct" Id T Name | (hp.subst-proj-list X Names Es)]
  X Names ["project" Id E I] -> ["project" Id (hp.subst-proj X Names E) I]
  X Names ["prim" Id Op A] -> ["prim" Id Op (hp.subst-proj X Names A)]
  X Names ["prim" Id Op A B] -> ["prim" Id Op (hp.subst-proj X Names A) (hp.subst-proj X Names B)]
  X Names ["call" Id Name Arg] -> ["call" Id Name (hp.subst-proj X Names Arg)]
  X Names ["apply" Id F A] -> ["apply" Id (hp.subst-proj X Names F) (hp.subst-proj X Names A)]
  X Names ["emit" Id Name E] -> ["emit" Id Name (hp.subst-proj X Names E)]
  X Names ["perform" Id Eff Op E] -> ["perform" Id Eff Op (hp.subst-proj X Names E)]
  X Names ["scope" Id E] -> ["scope" Id (hp.subst-proj X Names E)]
  X Names ["spawn" Id E] -> ["spawn" Id (hp.subst-proj X Names E)]
  X Names ["await" Id E] -> ["await" Id (hp.subst-proj X Names E)]
  X Names ["cancel" Id E] -> ["cancel" Id (hp.subst-proj X Names E)]
  X Names ["close" Id E] -> ["close" Id (hp.subst-proj X Names E)]
  X Names ["sleep" Id E] -> ["sleep" Id (hp.subst-proj X Names E)]
  X Names ["receive" Id E] -> ["receive" Id (hp.subst-proj X Names E)]
  X Names ["send" Id Ch E] -> ["send" Id (hp.subst-proj X Names Ch) (hp.subst-proj X Names E)]
  X Names ["resume" Id K E] -> ["resume" Id K (hp.subst-proj X Names E)]
  _ _ E -> E)

(define hp.sink-list
  [] -> []
  [E | Es] -> [(hp.sink E) | (hp.sink-list Es)])

(define hp.sink-arms
  [] -> []
  [[Name Vs Body] | Arms] -> [[Name Vs (hp.sink Body)] | (hp.sink-arms Arms)])

(define hp.sink-clauses
  [] -> []
  [[Op V Body] | Cs] -> [[Op V (hp.sink Body)] | (hp.sink-clauses Cs)]
  [[Op V K Body] | Cs] -> [[Op V K (hp.sink Body)] | (hp.sink-clauses Cs)])

\\ Generic allocation sinking: runs BEFORE pc.rewrite so sunk constructors/tuples
\\ disappear completely before RC or reuse analysis sees them.
(define hp.sink
  \\ Sink let-bound constructor immediately consumed by match:
  ["let" Id X ["construct" CId _ Name | Es] ["match" MId ["var" _ X] | Arms]] ->
    (let Arm (hp.find-arm Name Arms)
      (if (and (not (= Arm none)) (not (element? X (pc.free-arms Arms))))
          (hp.sink (hp.bind-lets CId (hd Arm) Es (hd (tl Arm))))
          ["let" Id X ["construct" CId (mg.nth 2 ["construct" CId "" Name]) Name | (hp.sink-list Es)]
                 ["match" MId ["var" MId X] | (hp.sink-arms Arms)]]))
    where (not (element? X (pc.free-arms Arms)))
  \\ Sink let-bound tuple only accessed via project:
  ["let" Id X ["tuple" TId | Es] Body] ->
    (let Names (hp.field-names TId Es 0)
      (hp.sink (hp.bind-lets TId Names Es (hp.subst-proj X Names Body))))
    where (and (> (length Es) 0) (hp.project-only? X Body))
  \\ Case-of-case: match on an if whose branches are known constructors:
  ["match" MId ["if" IId C ["construct" C1 T1 N1 | Es1] ["construct" C2 T2 N2 | Es2]] | Arms] ->
    (let A1 (hp.find-arm N1 Arms) A2 (hp.find-arm N2 Arms)
      (if (and (not (= A1 none)) (not (= A2 none)))
          (hp.sink ["if" IId C
                      (hp.bind-lets C1 (hd A1) Es1 (hd (tl A1)))
                      (hp.bind-lets C2 (hd A2) Es2 (hd (tl A2)))])
          ["match" MId ["if" IId (hp.sink C) ["construct" C1 T1 N1 | (hp.sink-list Es1)]
                                            ["construct" C2 T2 N2 | (hp.sink-list Es2)]] | (hp.sink-arms Arms)]))
  ["let" Id V E Body] -> ["let" Id V (hp.sink E) (hp.sink Body)]
  ["if" Id C Y N] -> ["if" Id (hp.sink C) (hp.sink Y) (hp.sink N)]
  ["match" Id E | Arms] -> ["match" Id (hp.sink E) | (hp.sink-arms Arms)]
  ["tuple" Id | Es] -> ["tuple" Id | (hp.sink-list Es)]
  ["construct" Id T Name | Es] -> ["construct" Id T Name | (hp.sink-list Es)]
  ["project" Id E I] -> ["project" Id (hp.sink E) I]
  ["prim" Id Op A] -> ["prim" Id Op (hp.sink A)]
  ["prim" Id Op A B] -> ["prim" Id Op (hp.sink A) (hp.sink B)]
  ["call" Id Name Arg] -> ["call" Id Name (hp.sink Arg)]
  ["apply" Id F A] -> ["apply" Id (hp.sink F) (hp.sink A)]
  ["lambda" Id Param Arg Res Eff Capt Body] -> ["lambda" Id Param Arg Res Eff Capt (hp.sink Body)]
  ["emit" Id Name E] -> ["emit" Id Name (hp.sink E)]
  ["perform" Id Eff Op E] -> ["perform" Id Eff Op (hp.sink E)]
  ["handle" Id Eff Cs Body] -> ["handle" Id Eff (hp.sink-clauses Cs) (hp.sink Body)]
  ["resume" Id K E] -> ["resume" Id K (hp.sink E)]
  ["scope" Id E] -> ["scope" Id (hp.sink E)]
  ["spawn" Id E] -> ["spawn" Id (hp.sink E)]
  ["await" Id E] -> ["await" Id (hp.sink E)]
  ["cancel" Id E] -> ["cancel" Id (hp.sink E)]
  ["close" Id E] -> ["close" Id (hp.sink E)]
  ["sleep" Id E] -> ["sleep" Id (hp.sink E)]
  ["receive" Id E] -> ["receive" Id (hp.sink E)]
  ["send" Id Ch E] -> ["send" Id (hp.sink Ch) (hp.sink E)]
  E -> E)

\\ Detect whether variable P is matched with reuse mode inside E.
(define hp.reuses-var-arms?
  [] -> false
  [[_ _ _ reuse _] | _] -> true
  [_ | Arms] -> (hp.reuses-var-arms? Arms))

(define hp.reuses-var?
  P ["match-rc" _ true ["var" _ P] | Arms] -> (hp.reuses-var-arms? Arms)
  P ["let" _ _ E Body] -> (or (hp.reuses-var? P E) (hp.reuses-var? P Body))
  P ["if" _ _ Y N] -> (or (hp.reuses-var? P Y) (hp.reuses-var? P N))
  P ["match-rc" _ _ _ | Arms] -> (hp.reuses-var-in-arms? P Arms)
  _ _ -> false)

(define hp.reuses-var-in-arms?
  _ [] -> false
  P [[_ _ Body _ _] | Arms] -> (or (hp.reuses-var? P Body) (hp.reuses-var-in-arms? P Arms)))

\\ Check if a function body contains a self-tail-call to Self.
(define hp.has-self-tail?
  Self ["call" _ Self ["tuple" _ | _]] -> true
  Self ["let" _ _ _ Body] -> (hp.has-self-tail? Self Body)
  Self ["if" _ _ Y N] -> (or (hp.has-self-tail? Self Y) (hp.has-self-tail? Self N))
  Self ["match-rc" _ _ _ | Arms] -> (hp.has-self-tail-arms? Self Arms)
  _ _ -> false)

(define hp.has-self-tail-arms?
  _ [] -> false
  Self [[_ _ Body _ _] | Arms] -> (or (hp.has-self-tail? Self Body) (hp.has-self-tail-arms? Self Arms)))

\\ Return the first loop-carried pointer parameter [Var Index] in Fields that
\\ is reused in-place inside a self-tail-recursive function, or none.
(define hp.find-guarded-param
  [] _ _ -> none
  [[Var Type] | Rest] Body I ->
    (if (and (mg.pointer? Type) (hp.reuses-var? Var Body))
        [Var I]
        (hp.find-guarded-param Rest Body (+ I 1))))

(define hp.unique-loop-param
  Self Fields Body ->
    (if (and (not (= Fields none)) (hp.has-self-tail? Self Body))
        (hp.find-guarded-param Fields Body 0)
        none))

\\ ---- Small & Single-Use Function Inlining Pass ----

(define hp.ast-size-list
  [] -> 0
  [E | Es] -> (+ (hp.ast-size E) (hp.ast-size-list Es)))

(define hp.ast-size-arms
  [] -> 0
  [[_ _ Body] | Arms] -> (+ 1 (+ (hp.ast-size Body) (hp.ast-size-arms Arms))))

(define hp.ast-size
  ["let" _ _ E Body] -> (+ 1 (+ (hp.ast-size E) (hp.ast-size Body)))
  ["if" _ C Y N] -> (+ 1 (+ (hp.ast-size C) (+ (hp.ast-size Y) (hp.ast-size N))))
  ["match" _ E | Arms] -> (+ 1 (+ (hp.ast-size E) (hp.ast-size-arms Arms)))
  ["tuple" _ | Es] -> (+ 1 (hp.ast-size-list Es))
  ["construct" _ _ _ | Es] -> (+ 1 (hp.ast-size-list Es))
  ["project" _ E _] -> (+ 1 (hp.ast-size E))
  ["prim" _ _ A] -> (+ 1 (hp.ast-size A))
  ["prim" _ _ A B] -> (+ 1 (+ (hp.ast-size A) (hp.ast-size B)))
  ["call" _ _ Arg] -> (+ 1 (hp.ast-size Arg))
  ["apply" _ F A] -> (+ 1 (+ (hp.ast-size F) (hp.ast-size A)))
  _ -> 1)

(define hp.inlinable-list?
  [] -> true
  [E | Es] -> (and (hp.inlinable-ast? E) (hp.inlinable-list? Es)))

(define hp.inlinable-arms?
  [] -> true
  [[_ _ Body] | Arms] -> (and (hp.inlinable-ast? Body) (hp.inlinable-arms? Arms)))

(define hp.inlinable-ast?
  ["int" _ _] -> true
  ["bool" _ _] -> true
  ["bytes" _ _] -> true
  ["var" _ _] -> true
  ["let" _ _ E Body] -> (and (hp.inlinable-ast? E) (hp.inlinable-ast? Body))
  ["if" _ C Y N] -> (and (hp.inlinable-ast? C) (and (hp.inlinable-ast? Y) (hp.inlinable-ast? N)))
  ["match" _ E | Arms] -> (and (hp.inlinable-ast? E) (hp.inlinable-arms? Arms))
  ["tuple" _ | Es] -> (hp.inlinable-list? Es)
  ["construct" _ _ _ | Es] -> (hp.inlinable-list? Es)
  ["project" _ E _] -> (hp.inlinable-ast? E)
  ["prim" _ _ A] -> (hp.inlinable-ast? A)
  ["prim" _ _ A B] -> (and (hp.inlinable-ast? A) (hp.inlinable-ast? B))
  ["call" _ _ Arg] -> (hp.inlinable-ast? Arg)
  _ -> false)

(define hp.count-calls-list
  _ [] -> 0
  Name [E | Es] -> (+ (hp.count-calls Name E) (hp.count-calls-list Name Es)))

(define hp.count-calls-arms
  _ [] -> 0
  Name [[_ _ Body] | Arms] -> (+ (hp.count-calls Name Body) (hp.count-calls-arms Name Arms)))

(define hp.count-calls-clauses
  _ [] -> 0
  Name [[_ _ Body] | Cs] -> (+ (hp.count-calls Name Body) (hp.count-calls-clauses Name Cs))
  Name [[_ _ _ Body] | Cs] -> (+ (hp.count-calls Name Body) (hp.count-calls-clauses Name Cs)))

(define hp.count-calls
  Name ["call" _ Name Arg] -> (+ 1 (hp.count-calls Name Arg))
  Name ["call" _ _ Arg] -> (hp.count-calls Name Arg)
  Name ["let" _ _ E Body] -> (+ (hp.count-calls Name E) (hp.count-calls Name Body))
  Name ["if" _ C Y N] -> (+ (hp.count-calls Name C) (+ (hp.count-calls Name Y) (hp.count-calls Name N)))
  Name ["match" _ E | Arms] -> (+ (hp.count-calls Name E) (hp.count-calls-arms Name Arms))
  Name ["tuple" _ | Es] -> (hp.count-calls-list Name Es)
  Name ["construct" _ _ _ | Es] -> (hp.count-calls-list Name Es)
  Name ["project" _ E _] -> (hp.count-calls Name E)
  Name ["prim" _ _ A] -> (hp.count-calls Name A)
  Name ["prim" _ _ A B] -> (+ (hp.count-calls Name A) (hp.count-calls Name B))
  Name ["apply" _ F A] -> (+ (hp.count-calls Name F) (hp.count-calls Name A))
  Name ["lambda" _ _ _ _ _ _ Body] -> (hp.count-calls Name Body)
  Name ["emit" _ _ E] -> (hp.count-calls Name E)
  Name ["perform" _ _ _ E] -> (hp.count-calls Name E)
  Name ["handle" _ _ Cs Body] -> (+ (hp.count-calls-clauses Name Cs) (hp.count-calls Name Body))
  Name ["resume" _ _ E] -> (hp.count-calls Name E)
  Name ["scope" _ E] -> (hp.count-calls Name E)
  Name ["spawn" _ E] -> (hp.count-calls Name E)
  Name ["await" _ E] -> (hp.count-calls Name E)
  Name ["cancel" _ E] -> (hp.count-calls Name E)
  Name ["close" _ E] -> (hp.count-calls Name E)
  Name ["sleep" _ E] -> (hp.count-calls Name E)
  Name ["receive" _ E] -> (hp.count-calls Name E)
  Name ["send" _ Ch E] -> (+ (hp.count-calls Name Ch) (hp.count-calls Name E))
  _ _ -> 0)

(define hp.total-calls
  _ [] -> 0
  Name [F | Fs] -> (+ (hp.count-calls Name (arm.field "body" F)) (hp.total-calls Name Fs)))

(define hp.has-match?
  ["match" | _] -> true
  ["let" _ _ E Body] -> (or (hp.has-match? E) (hp.has-match? Body))
  ["if" _ C Y N] -> (or (hp.has-match? C) (or (hp.has-match? Y) (hp.has-match? N)))
  ["tuple" _ | Es] -> (hp.any-match? Es)
  ["construct" _ _ _ | Es] -> (hp.any-match? Es)
  ["project" _ E _] -> (hp.has-match? E)
  ["prim" _ _ A] -> (hp.has-match? A)
  ["prim" _ _ A B] -> (or (hp.has-match? A) (hp.has-match? B))
  ["call" _ _ A] -> (hp.has-match? A)
  _ -> false)

(define hp.any-match?
  [] -> false
  [E | Es] -> (or (hp.has-match? E) (hp.any-match? Es)))

(define hp.build-inlines
  [] _ -> []
  [F | Fs] AllFs ->
    (let Name (arm.field "name" F)
         Shape (mg.optional Name (value mg.*shapes*) none)
         Body (if (= Shape none) (arm.field "body" F) (mg.nth 1 Shape))
         Params (if (= Shape none) [(arm.field "parameter_id" F)] (map (function hd) (hd Shape)))
         Size (hp.ast-size Body)
         SelfCalls (hp.count-calls Name Body)
         TotalCalls (hp.total-calls Name AllFs)
         Eligible (and (= [] (arm.field "effects" F))
                       (and (= SelfCalls 0)
                            (and (hp.inlinable-ast? Body)
                                 (or (and (<= Size 24) (not (hp.has-match? Body)))
                                     (and (= TotalCalls 1) (<= Size 65))))))
      (if Eligible
          [[Name (= Shape none) Params Body] | (hp.build-inlines Fs AllFs)]
          (hp.build-inlines Fs AllFs))))

\\ Fresh ID & variable alpha-renaming for inlined bodies.
(define hp.fresh-id
  Tag Id ->
    (let Orig (mg.optional Id (value mg.*origins*) Id)
         Fresh (make-string "~Ai~A" Tag Id)
         Rec (set mg.*origins* [[Fresh Orig] | (value mg.*origins*)])
      Fresh))

(define hp.rename-var
  V Map -> (mg.optional V Map V))

(define hp.bind-renames
  _ [] Map -> [[] Map]
  Tag [V | Vs] Map ->
    (let NV (make-string "__i~A_~A" Tag V)
         Rest (hp.bind-renames Tag Vs [[V NV] | Map])
      [[NV | (hd Rest)] (hd (tl Rest))]))

(define hp.freshen-list
  _ _ [] -> []
  Tag Map [E | Es] -> [(hp.freshen Tag Map E) | (hp.freshen-list Tag Map Es)])

(define hp.freshen-arms
  _ _ [] -> []
  Tag Map [[Name Vs Body] | Arms] ->
    (let R (hp.bind-renames Tag Vs Map)
      [[Name (hd R) (hp.freshen Tag (hd (tl R)) Body)] | (hp.freshen-arms Tag Map Arms)]))

(define hp.freshen
  Tag Map ["int" Id N] -> ["int" (hp.fresh-id Tag Id) N]
  Tag Map ["bool" Id B] -> ["bool" (hp.fresh-id Tag Id) B]
  Tag Map ["bytes" Id B] -> ["bytes" (hp.fresh-id Tag Id) B]
  Tag Map ["var" Id V] -> ["var" (hp.fresh-id Tag Id) (hp.rename-var V Map)]
  Tag Map ["let" Id V E Body] ->
    (let NV (make-string "__i~A_~A" Tag V)
      ["let" (hp.fresh-id Tag Id) NV (hp.freshen Tag Map E) (hp.freshen Tag [[V NV] | Map] Body)])
  Tag Map ["if" Id C Y N] ->
    ["if" (hp.fresh-id Tag Id) (hp.freshen Tag Map C) (hp.freshen Tag Map Y) (hp.freshen Tag Map N)]
  Tag Map ["match" Id E | Arms] ->
    ["match" (hp.fresh-id Tag Id) (hp.freshen Tag Map E) | (hp.freshen-arms Tag Map Arms)]
  Tag Map ["tuple" Id | Es] -> ["tuple" (hp.fresh-id Tag Id) | (hp.freshen-list Tag Map Es)]
  Tag Map ["construct" Id T Name | Es] -> ["construct" (hp.fresh-id Tag Id) T Name | (hp.freshen-list Tag Map Es)]
  Tag Map ["project" Id E I] -> ["project" (hp.fresh-id Tag Id) (hp.freshen Tag Map E) I]
  Tag Map ["prim" Id Op A] -> ["prim" (hp.fresh-id Tag Id) Op (hp.freshen Tag Map A)]
  Tag Map ["prim" Id Op A B] -> ["prim" (hp.fresh-id Tag Id) Op (hp.freshen Tag Map A) (hp.freshen Tag Map B)]
  Tag Map ["call" Id Name Arg] -> ["call" (hp.fresh-id Tag Id) Name (hp.freshen Tag Map Arg)]
  _ _ E -> E)

(define hp.inline-list
  _ [] -> []
  D [E | Es] -> [(hp.inline D E) | (hp.inline-list D Es)])

(define hp.inline-arms
  _ [] -> []
  D [[Name Vs Body] | Arms] -> [[Name Vs (hp.inline D Body)] | (hp.inline-arms D Arms)])

(define hp.inline-clauses
  _ [] -> []
  D [[Op V Body] | Cs] -> [[Op V (hp.inline D Body)] | (hp.inline-clauses D Cs)]
  D [[Op V K Body] | Cs] -> [[Op V K (hp.inline D Body)] | (hp.inline-clauses D Cs)])

(define hp.inline
  0 E -> E
  D ["call" CId Name Arg] ->
    (let Entry (mg.optional Name (value hp.*inlines*) none)
         Arg2 (hp.inline D Arg)
      (if (= Entry none)
          ["call" CId Name Arg2]
          (let Single? (hd Entry)
               Params (mg.nth 1 Entry)
               Body (mg.nth 2 Entry)
               Tag (let N (+ (value hp.*inline-seq*) 1) Set (set hp.*inline-seq* N) N)
            (if Single?
                (let R (hp.bind-renames Tag Params [])
                     FreshBody (hp.freshen Tag (hd (tl R)) Body)
                  (hp.inline (- D 1) ["let" (hp.fresh-id Tag CId) (hd (hd R)) Arg2 FreshBody]))
                (if (and (cons? Arg2) (and (= (hd Arg2) "tuple") (= (length (tl (tl Arg2))) (length Params))))
                    (let R (hp.bind-renames Tag Params [])
                         FreshBody (hp.freshen Tag (hd (tl R)) Body)
                      (hp.inline (- D 1) (hp.bind-lets (hp.fresh-id Tag CId) (hd R) (tl (tl Arg2)) FreshBody)))
                    ["call" CId Name Arg2])))))
  D ["let" Id V E Body] -> ["let" Id V (hp.inline D E) (hp.inline D Body)]
  D ["if" Id C Y N] -> ["if" Id (hp.inline D C) (hp.inline D Y) (hp.inline D N)]
  D ["match" Id E | Arms] -> ["match" Id (hp.inline D E) | (hp.inline-arms D Arms)]
  D ["tuple" Id | Es] -> ["tuple" Id | (hp.inline-list D Es)]
  D ["construct" Id T Name | Es] -> ["construct" Id T Name | (hp.inline-list D Es)]
  D ["project" Id E I] -> ["project" Id (hp.inline D E) I]
  D ["prim" Id Op A] -> ["prim" Id Op (hp.inline D A)]
  D ["prim" Id Op A B] -> ["prim" Id Op (hp.inline D A) (hp.inline D B)]
  D ["apply" Id F A] -> ["apply" Id (hp.inline D F) (hp.inline D A)]
  D ["lambda" Id Param Arg Res Eff Capt Body] -> ["lambda" Id Param Arg Res Eff Capt (hp.inline D Body)]
  D ["emit" Id Name E] -> ["emit" Id Name (hp.inline D E)]
  D ["perform" Id Eff Op E] -> ["perform" Id Eff Op (hp.inline D E)]
  D ["handle" Id Eff Cs Body] -> ["handle" Id Eff (hp.inline-clauses D Cs) (hp.inline D Body)]
  D ["resume" Id K E] -> ["resume" Id K (hp.inline D E)]
  D ["scope" Id E] -> ["scope" Id (hp.inline D E)]
  D ["spawn" Id E] -> ["spawn" Id (hp.inline D E)]
  D ["await" Id E] -> ["await" Id (hp.inline D E)]
  D ["cancel" Id E] -> ["cancel" Id (hp.inline D E)]
  D ["close" Id E] -> ["close" Id (hp.inline D E)]
  D ["sleep" Id E] -> ["sleep" Id (hp.inline D E)]
  D ["receive" Id E] -> ["receive" Id (hp.inline D E)]
  D ["send" Id Ch E] -> ["send" Id (hp.inline D Ch) (hp.inline D E)]
  _ E -> E)

(define hp.opt-all
  [] -> []
  [F | Fs] ->
    (let Name (arm.field "name" F)
         Shape (mg.optional Name (value mg.*shapes*) none)
         RawBody (if (= Shape none) (arm.field "body" F) (mg.nth 1 Shape))
      [[Name (hp.sink (hp.inline 2 RawBody))] | (hp.opt-all Fs)]))

\\ ---- Unboxed 2-Tuple Return Analysis & Rewrite (returns field0 in x0, field1 in x2) ----

(define hp.tails-unbox2-arms?
  _ [] -> true
  Name [[_ _ Body] | Arms] -> (and (hp.tails-unbox2? Name Body) (hp.tails-unbox2-arms? Name Arms)))

(define hp.tails-unbox2?
  _ ["tuple" _ _ _] -> true
  Name ["call" _ Name ["tuple" _ | _]] -> true
  Name ["let" _ _ _ Body] -> (hp.tails-unbox2? Name Body)
  Name ["let-unbox2" _ _ _ _ _ Body] -> (hp.tails-unbox2? Name Body)
  Name ["if" _ _ Y N] -> (and (hp.tails-unbox2? Name Y) (hp.tails-unbox2? Name N))
  Name ["match" _ _ | Arms] -> (hp.tails-unbox2-arms? Name Arms)
  _ _ -> false)

(define hp.calls-unbox2-list?
  _ [] -> true
  Name [E | Es] -> (and (hp.calls-unbox2? Name E) (hp.calls-unbox2-list? Name Es)))

(define hp.calls-unbox2-arms?
  _ [] -> true
  Name [[_ _ Body] | Arms] -> (and (hp.calls-unbox2? Name Body) (hp.calls-unbox2-arms? Name Arms)))

(define hp.calls-unbox2-clauses?
  _ [] -> true
  Name [[_ _ Body] | Cs] -> (and (hp.calls-unbox2? Name Body) (hp.calls-unbox2-clauses? Name Cs))
  Name [[_ _ _ Body] | Cs] -> (and (hp.calls-unbox2? Name Body) (hp.calls-unbox2-clauses? Name Cs)))

\\ Every call to Name must be in a let-bound project-only position (or direct self-tail, which
\\ is only checked at non-tail positions here — we require ALL calls to Name to be let-project-only).
(define hp.calls-unbox2?
  Name ["let" _ V ["call" _ Name ["tuple" _ | Args]] Body] ->
    (and (hp.project-only? V Body)
         (and (hp.calls-unbox2-list? Name Args) (hp.calls-unbox2? Name Body)))
  Name ["call" _ Name _] -> false
  Name ["call" _ _ Arg] -> (hp.calls-unbox2? Name Arg)
  Name ["let" _ _ E Body] -> (and (hp.calls-unbox2? Name E) (hp.calls-unbox2? Name Body))
  Name ["let-unbox2" _ _ _ _ Arg Body] -> (and (hp.calls-unbox2? Name Arg) (hp.calls-unbox2? Name Body))
  Name ["if" _ C Y N] -> (and (hp.calls-unbox2? Name C) (and (hp.calls-unbox2? Name Y) (hp.calls-unbox2? Name N)))
  Name ["match" _ E | Arms] -> (and (hp.calls-unbox2? Name E) (hp.calls-unbox2-arms? Name Arms))
  Name ["tuple" _ | Es] -> (hp.calls-unbox2-list? Name Es)
  Name ["construct" _ _ _ | Es] -> (hp.calls-unbox2-list? Name Es)
  Name ["project" _ E _] -> (hp.calls-unbox2? Name E)
  Name ["prim" _ _ A] -> (hp.calls-unbox2? Name A)
  Name ["prim" _ _ A B] -> (and (hp.calls-unbox2? Name A) (hp.calls-unbox2? Name B))
  Name ["apply" _ F A] -> (and (hp.calls-unbox2? Name F) (hp.calls-unbox2? Name A))
  Name ["lambda" _ _ _ _ _ _ Body] -> (hp.calls-unbox2? Name Body)
  Name ["emit" _ _ E] -> (hp.calls-unbox2? Name E)
  Name ["perform" _ _ _ E] -> (hp.calls-unbox2? Name E)
  Name ["handle" _ _ Cs Body] -> (and (hp.calls-unbox2-clauses? Name Cs) (hp.calls-unbox2? Name Body))
  Name ["resume" _ _ E] -> (hp.calls-unbox2? Name E)
  Name ["scope" _ E] -> (hp.calls-unbox2? Name E)
  Name ["spawn" _ E] -> (hp.calls-unbox2? Name E)
  Name ["await" _ E] -> (hp.calls-unbox2? Name E)
  Name ["cancel" _ E] -> (hp.calls-unbox2? Name E)
  Name ["close" _ E] -> (hp.calls-unbox2? Name E)
  Name ["sleep" _ E] -> (hp.calls-unbox2? Name E)
  Name ["receive" _ E] -> (hp.calls-unbox2? Name E)
  Name ["send" _ Ch E] -> (and (hp.calls-unbox2? Name Ch) (hp.calls-unbox2? Name E))
  _ _ -> true)

(define hp.all-bodies-unbox2?
  _ [] -> true
  Name [[_ Body] | Rest] -> (and (hp.calls-unbox2? Name Body) (hp.all-bodies-unbox2? Name Rest)))

(define hp.is-2tuple-type?
  ["Tuple" _ _] -> true
  _ -> false)

(define hp.exported?
  _ [] -> false
  Name [[Name _] | _] -> true
  Name [_ | Rest] -> (hp.exported? Name Rest))

(define hp.find-unbox2-fns
  [] _ _ -> []
  [F | Fs] Entry OptBodies ->
    (let Name (arm.field "name" F)
         Shape (mg.optional Name (value mg.*shapes*) none)
         Res (arm.field "result_type" F)
         Body (mg.optional Name OptBodies ["int" "0" "0"])
         Ok (and (not (value mg.*tasks*))
                 (and (= [] (arm.field "effects" F))
                      (and (not (= Shape none))
                           (and (not (= Name Entry))
                                (and (not (hp.exported? Name (value mg.*exports*)))
                                     (and (hp.is-2tuple-type? Res)
                                          (and (hp.tails-unbox2? Name Body)
                                               (hp.all-bodies-unbox2? Name OptBodies))))))))
      (if Ok [[Name Res] | (hp.find-unbox2-fns Fs Entry OptBodies)]
          (hp.find-unbox2-fns Fs Entry OptBodies))))

(define hp.rewrite-unbox2-list
  _ [] -> []
  Set [E | Es] -> [(hp.rewrite-unbox2 Set E) | (hp.rewrite-unbox2-list Set Es)])

(define hp.rewrite-unbox2-arms
  _ [] -> []
  Set [[Name Vs Body] | Arms] -> [[Name Vs (hp.rewrite-unbox2 Set Body)] | (hp.rewrite-unbox2-arms Set Arms)])

(define hp.rewrite-unbox2-clauses
  _ [] -> []
  Set [[Op V Body] | Cs] -> [[Op V (hp.rewrite-unbox2 Set Body)] | (hp.rewrite-unbox2-clauses Set Cs)]
  Set [[Op V K Body] | Cs] -> [[Op V K (hp.rewrite-unbox2 Set Body)] | (hp.rewrite-unbox2-clauses Set Cs)])

(define hp.rewrite-unbox2
  Set ["let" Id V ["call" CId Name Arg] Body] ->
    (if (and (not (= (mg.optional Name Set none) none)) (hp.project-only? V Body))
        (let V0 (make-string "__u0_~A" Id)
             V1 (make-string "__u1_~A" Id)
          ["let-unbox2" Id V0 V1 Name (hp.rewrite-unbox2 Set Arg)
            (hp.rewrite-unbox2 Set (hp.subst-proj V [V0 V1] Body))])
        ["let" Id V ["call" CId Name (hp.rewrite-unbox2 Set Arg)] (hp.rewrite-unbox2 Set Body)])
  Set ["let" Id V E Body] -> ["let" Id V (hp.rewrite-unbox2 Set E) (hp.rewrite-unbox2 Set Body)]
  Set ["if" Id C Y N] -> ["if" Id (hp.rewrite-unbox2 Set C) (hp.rewrite-unbox2 Set Y) (hp.rewrite-unbox2 Set N)]
  Set ["match" Id E | Arms] -> ["match" Id (hp.rewrite-unbox2 Set E) | (hp.rewrite-unbox2-arms Set Arms)]
  Set ["tuple" Id | Es] -> ["tuple" Id | (hp.rewrite-unbox2-list Set Es)]
  Set ["construct" Id T Name | Es] -> ["construct" Id T Name | (hp.rewrite-unbox2-list Set Es)]
  Set ["project" Id E I] -> ["project" Id (hp.rewrite-unbox2 Set E) I]
  Set ["prim" Id Op A] -> ["prim" Id Op (hp.rewrite-unbox2 Set A)]
  Set ["prim" Id Op A B] -> ["prim" Id Op (hp.rewrite-unbox2 Set A) (hp.rewrite-unbox2 Set B)]
  Set ["call" Id Name Arg] -> ["call" Id Name (hp.rewrite-unbox2 Set Arg)]
  Set ["apply" Id F A] -> ["apply" Id (hp.rewrite-unbox2 Set F) (hp.rewrite-unbox2 Set A)]
  Set ["lambda" Id P A R Eff C Body] -> ["lambda" Id P A R Eff C (hp.rewrite-unbox2 Set Body)]
  Set ["emit" Id Name E] -> ["emit" Id Name (hp.rewrite-unbox2 Set E)]
  Set ["perform" Id Eff Op E] -> ["perform" Id Eff Op (hp.rewrite-unbox2 Set E)]
  Set ["handle" Id Eff Cs Body] -> ["handle" Id Eff (hp.rewrite-unbox2-clauses Set Cs) (hp.rewrite-unbox2 Set Body)]
  Set ["resume" Id K E] -> ["resume" Id K (hp.rewrite-unbox2 Set E)]
  Set ["scope" Id E] -> ["scope" Id (hp.rewrite-unbox2 Set E)]
  Set ["spawn" Id E] -> ["spawn" Id (hp.rewrite-unbox2 Set E)]
  Set ["await" Id E] -> ["await" Id (hp.rewrite-unbox2 Set E)]
  Set ["cancel" Id E] -> ["cancel" Id (hp.rewrite-unbox2 Set E)]
  Set ["close" Id E] -> ["close" Id (hp.rewrite-unbox2 Set E)]
  Set ["sleep" Id E] -> ["sleep" Id (hp.rewrite-unbox2 Set E)]
  Set ["receive" Id E] -> ["receive" Id (hp.rewrite-unbox2 Set E)]
  Set ["send" Id Ch E] -> ["send" Id (hp.rewrite-unbox2 Set Ch) (hp.rewrite-unbox2 Set E)]
  _ E -> E)

(define hp.rewrite-all-unbox2
  _ [] -> []
  Set [[Name Body] | Rest] -> [[Name (hp.rewrite-unbox2 Set Body)] | (hp.rewrite-all-unbox2 Set Rest)])
