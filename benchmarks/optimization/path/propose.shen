\\ Compose a candidate leaf with its owned parent. The independent
\\ validator must prove the routing and the argument bindings for every arm.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

(define path.get
  K [object | Rest] -> (path.get K Rest)
  K [[K V] | _] -> V
  K [_ | Rest] -> (path.get K Rest))

(define path.by
  K V [] -> none
  K V [F | Fs] -> (if (= V (path.get K F)) F (path.by K V Fs)))

(define path.tag
  C [] Ds N -> (path.tag C (path.get "constructors" (hd Ds)) (tl Ds) N)
  C [X | Xs] Ds N -> (if (= C (path.get "name" X)) N (path.tag C Xs Ds (+ 1 N))))

(define path.power
  1 -> 0
  N -> (+ 1 (path.power (/ N 2))))

(define path.shift
  X I [X | _] -> I
  X I [_ | Xs] -> (path.shift X (+ 1 I) Xs))

(define path.sizes
  D W -> (element? D ["1" "2" "4" "8" "16" "32" "64" "128" "256"])
    where (element? W [2 4 8])
  _ _ -> false)

(define path.splice
  Id C W D Leaf ->
    (let Tag (path.tag C [] (value path.*data*) 7)
         Check ["mov x15, x8" "ldr w0, [x8]" "cmp w0, #1" "b.ne 9f"
                "ldrh w0, [x8, #4]" (make-string "cmp w0, #~A" Tag) "b.ne 9f"
                "tbnz x9, #63, 9f"
                (make-string "ubfx x0, x9, #~A, #~A" (path.shift D 0 ["1" "2" "4" "8" "16" "32" "64" "128" "256"]) (path.power W))
                "add x0, x15, x0, lsl #3" "ldr x8, [x0, #8]"]
         Inner (subst "mov x0, x15" "mov x0, x8" (path.get "code" Leaf))
      [[object ["id" Id] ["variant" C] ["leaf" (path.get "id" Leaf)]
               ["code" (append Check (append Inner ["mov x8, x15"]))]]]))

(define path.try
  _ _ _ _ none -> []
  Id C W D F ->
    (let Leaf (path.by "id" (path.get "id" F) (value path.*leaves*))
       (if (= Leaf none) [] (path.splice Id C W D Leaf))))

(define path.first
  Id C W D ["if" _ _ Yes _] -> (path.first Id C W D Yes)
  Id C W D ["construct" _ _ C ["call" _ F _] | _] ->
    (path.try Id C W D (path.by "name" F (value path.*functions*)))
  _ _ _ _ _ -> [])

(define path.arm
  Id Tree Key [C Vs ["let" _ Index
     ["prim" _ "div" ["prim" _ "sub" ["var" _ Key]
       ["prim" _ "mul" ["int" _ Base] ["prim" _ "div" ["var" _ Key] ["int" _ Base]]]]
       ["int" _ D]] Body]] ->
    (path.first Id C (length Vs) D Body) where (path.sizes D (length Vs))
  _ _ _ _ -> [])

(define path.arms
  _ _ _ [] -> []
  Id Tree Key [A | Rest] -> (append (path.arm Id Tree Key A) (path.arms Id Tree Key Rest)))

(define path.find
  Id P [Tree Key | _] ["match" _ ["var" _ Tree] | Arms] ->
    (path.arms Id Tree Key Arms)
  Id P Args ["let" _ X ["project" _ ["var" _ P] _] B] ->
    (path.find Id P (append Args [X]) B)
  _ _ _ _ -> [])

(define path.all
  [] -> []
  [F | Fs] -> (append (path.find (path.get "id" F) (path.get "parameter_id" F) [] (path.get "body" F))
                      (path.all Fs)))

(let Args (value *argv*)
     A (json.parse (read-file-as-string (nth 3 Args)) [[depth-limit 256] [byte-limit 16777216]])
     Fs (set path.*functions* (path.get "functions" A))
     Ds (set path.*data* (path.get "datatypes" A))
     Leaves (set path.*leaves* (json.parse (read-file-as-string (nth 4 Args)) []))
  (write-to-file (nth 5 Args) (json.stringify (path.all Fs) [])))
