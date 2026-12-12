\\ Print every reachable labeled edge, including cancellation races.
\\ The projection checks all durable fields before abbreviating a slot.
(set fh.*lib* (cn (nth 2 (value *argv*)) "/"))
(set fh.*root* (cn (nth 3 (value *argv*)) "/"))
(map (/. F (load (cn (value fh.*root*) F)))
     ["harness/common.shen" "models/service/accepted-job.shen" "models/service/wait.shen"])

(define wg.slot
  _ [store [] [] [] 0] -> "empty"
  T [store [[0 D]] [[0 0 pending]] [[0 D [receipt T 0 D 0 0]]] 1] ->
    (if (= D 0) "original" "changed")
  T [store [[1 D] [0 D]] [[1 1 pending] [0 0 pending]]
           [[0 D [receipt T 0 D 1 1]] [0 D [receipt T 0 D 0 0]]] 2] -> "twice"
  _ _ -> (error "invalid durable records"))

(define wg.reply
  _ none -> "none"
  _ premature -> "premature"
  _ conflict -> "conflict"
  [T K D] [accepted [receipt T K D 0 0]] -> "accepted"
  [T K D] [accepted [receipt T K D 1 1]] -> "extra"
  _ _ -> (error "invalid tenant, key, digest or receipt"))

(define wg.state
  [R S] [[[P A] [Q B]] [X Y]] ->
    [(str P) (wg.reply R A) (str Q) (wg.reply S B) (wg.slot 0 X) (wg.slot 1 Y)])

(define wg.edges
  _ _ _ [] More -> More
  M R S [Action | Rest] More ->
    (let T (sw.step M R Action S)
      (if (= T disabled)
          (wg.edges M R S Rest More)
          (do (output "EDGE ~A~%" (json.stringify [(wg.state R S) (wg.action Action) (wg.state R T)] []))
              (wg.edges M R S Rest [T | More])))))

(define wg.action
  restart -> "restart"
  [I Act] -> (cn (str Act) (str I)))

(define wg.walk
  _ _ _ _ [] -> (output "COMPLETE~%")
  M R Actions Seen [S | Stack] ->
    (if (trap-error (shen.<-dict Seen S) (/. E false))
        (wg.walk M R Actions Seen Stack)
        (do (shen.dict-> Seen S true)
            (wg.walk M R Actions Seen (wg.edges M R S Actions Stack)))))

\\ Search the product of the wait model with an ordered list of partial
\\ state patterns. The remaining obligation is part of the visited key.
(define wg.matches
  [] [] -> true
  ["*" | P] [_ | S] -> (wg.matches P S)
  [X | P] [X | S] -> (wg.matches P S)
  _ _ -> false)

(define wg.children
  _ _ _ _ _ [] Acc -> Acc
  M R S [P | Ps] Path [A | As] Acc ->
    (let T (sw.step M R A S)
      (if (= T disabled) (wg.children M R S [P | Ps] Path As Acc)
          (let Rest (if (wg.matches P (wg.state R T)) Ps [P | Ps])
            (wg.children M R S [P | Ps] Path As [[T Rest [(wg.action A) | Path]] | Acc])))))

(define wg.bfs
  _ _ _ _ [] [] -> ["UNKNOWN"]
  M R As Seen [] Back -> (wg.bfs M R As Seen (reverse Back) [])
  _ _ _ _ [[_ [] Path] | _] _ -> ["WITNESS" (reverse Path)]
  M R As Seen [[S Goals Path] | Front] Back ->
    (if (trap-error (shen.<-dict Seen [S Goals]) (/. E false))
        (wg.bfs M R As Seen Front Back)
        (do (shen.dict-> Seen [S Goals] true)
            (wg.bfs M R As Seen Front (wg.children M R S Goals Path As Back)))))

(define wg.run
  M Kind ->
    (let R [[0 0 0] (if (= Kind "foreign") [1 0 0] [0 0 (if (= Kind "changed") 1 0)])]
         Acts [register dispatch commit cancel reply duplicate kill]
         Actions [restart | (append (map (/. A [0 A]) Acts) (map (/. A [1 A]) Acts))]
         Initial (sw.initial 2 R)
         Query [["lost" "none" "cold" "none" "original" "empty"]
                ["*" "*" "*" "*" "twice" "empty"]]
         Answer (wg.bfs (intern M) R Actions (shen.dict 4096) [[Initial Query []]] [])
      (do (output "QUERY ~A~%" (json.stringify Answer []))
          (wg.walk (intern M) R Actions (shen.dict 4096) [Initial]))))

(wg.run (nth 4 (value *argv*)) (nth 5 (value *argv*)))
