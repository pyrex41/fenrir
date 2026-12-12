\\ Compatibility for the 62-bit Shen/JIT. Same prime, base and code points
\\ as Búri's Horner recurrence. Never materialize a sum above p - 1.
(define fen.hash-plus
  X Y -> (let Gap (- (buri.cc-prime) Y)
           (if (>= X Gap) (- X Gap) (+ X Y))))

(define fen.times256
  X 0 -> X
  X K -> (fen.times256 (fen.hash-plus X X) (- K 1)))

(define buri.cc-step
  H C -> (fen.hash-plus (fen.hash-plus (fen.times256 H 8) H) (+ C 1)))
