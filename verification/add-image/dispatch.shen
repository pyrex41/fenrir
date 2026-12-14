\\ Search incoming edges. Retain the guard and the self-add as proof parameters.
(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])
(define disp.field
  W M D -> (/ (shen-jit.bit-and W M) D))
(define disp.edge
  P W -> (let D (disp.field W 16777184 32)
              S (if (< D 262144) D (- D 524288))
           [nonzero P (+ P (* 4 S)) (shen-jit.bit-and W 31) W])
    where (= (shen-jit.bit-and W 4278190080) 889192448)
  P W -> [advance P (+ P 4) (shen-jit.bit-and W 31) (disp.field W 4193280 1024) W]
    where (and (= (shen-jit.bit-and W 4290772992) 2432696320)
               (= (shen-jit.bit-and W 31) (disp.field W 992 32)))
  _ _ -> [])
(define disp.edges
  _ [] -> []
  P [W | Ws] -> [(disp.edge P (json.integer W)) | (disp.edges (+ P 4) Ws)])
(define disp.before
  _ [] -> []
  T [[nonzero P T R W] | Es] -> [[P R W] | (disp.before T Es)]
  T [_ | Es] -> (disp.before T Es))
(define disp.paths
  _ _ [] -> []
  T All [[advance P T R D W] | Es] ->
    (append (map (/. B [B [P R D W]]) (disp.before P All)) (disp.paths T All Es))
  T All [_ | Es] -> (disp.paths T All Es))
(define disp.solve
  [P T Ws] -> (let Es (disp.edges (json.integer P) Ws)
                (disp.paths (json.integer T) Es Es)))
(write-to-file "dispatch.json"
 (json.stringify (disp.solve (json.parse (read-file-as-string "window.json") [])) []))

\\ Join a load and call with the later guard and pointer advance.
(define disp.loads
  _ _ _ _ [] -> []
  PC G B D [[P W] [Q Call] | Rest] ->
    [[P W B D G] | (disp.loads PC G B D Rest)]
    where (and (= (+ P 8) PC)
               (= (shen-jit.bit-and W 4290772992) 960495616)
               (= (disp.field W 992 32) B)
               (= (disp.field W 4193280 1024) D)
               (= (shen-jit.bit-and W 31) G)
               (= (shen-jit.bit-and Call 4227858432) 2483027968))
  PC G B D [_ | Rest] -> (disp.loads PC G B D Rest))

(define disp.number
  _ [] -> []
  P [W | Ws] -> [[P (json.integer W)] | (disp.number (+ P 4) Ws)])
(define disp.prefix
  _ [] -> []
  Rows [[[PC G _] [_ B D _]] | More] ->
    (append (disp.loads PC G B D Rows)
            (disp.prefix Rows More)))
(define disp.propose
  [P T Ws] -> (disp.prefix (disp.number (json.integer P) Ws) (disp.solve [P T Ws])))
(write-to-file "loads.json"
 (json.stringify (disp.propose (json.parse (read-file-as-string "window.json") [])) []))
