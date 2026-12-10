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
