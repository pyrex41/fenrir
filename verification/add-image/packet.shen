\\ Appended to capture.shen after the live definitions have been read back.
(define wire.byte
  N S -> (write-byte N S) where (and (integer? N) (and (>= N 0) (< N 256)))
  _ _ -> (simple-error "FKL octet outside domain"))

(define wire.text
  Tag X S -> (do (wire.byte Tag S)
                 (wire.byte (length (explode X)) S)
                 (map (/. C (wire.byte (string->n C) S)) (explode X))))

(define wire.term
  [] S -> (wire.byte 0 S)
  [A | B] S -> (do (wire.byte 1 S) (wire.term A S) (wire.term B S))
  false S -> (wire.byte 4 S)
  true S -> (wire.byte 5 S)
  X S -> (do (wire.byte 6 S) (wire.byte (+ 128 X) S)) where (number? X)
  X S -> (wire.text 3 X S) where (string? X)
  X S -> (wire.text 2 (str X) S))

(define wire.lookup
  Name [[defun Name Args Body] | _] -> [defun Name Args Body]
  Name [_ | Rest] -> (wire.lookup Name Rest)
  _ [] -> (simple-error "missing capture definition"))

(let Dir (nth 6 (value *argv*))
     Kernel (append (read-file (cn Dir "sys.kl"))
                    (append (read-file (cn Dir "writer.kl")) (read-file (cn Dir "core.kl"))))
     Fetch (/. F (wire.lookup F (append (value cap.installed) Kernel)))
     Base (map Fetch [tc0.i64.add-carry tc0.i64.sub-borrow tc0.i64.max-mag tc0.i64.min-mag
          tc0.i64.fits? tc0.i64.checked reverse shen.reverse-help length shen.length-h
          tc0.i64.cmp-msd tc0.i64.cmp-length tc0.i64.cmp tc0.i64.drop-zeros tc0.i64.strip
          tc0.i64.add-mag tc0.i64.sub-mag tc0.i64.add tc0.i64.digit tc0.i64.norm tc0.i64.mag
          tc0.i64.parse-chars tc0.i64.parse tc0.i64.digits tc0.i64.show tc0.arithmetic
          empty? fail shen.list? shen.arg->str shen.str->str shen.app shen.+string?
          hdstr explode shen.explode-h map shen.map-h])
     Extra (map Fetch [dm.run dm.run-from dm.step dm.phase dm.control dm.site
             tc1.step tc1.dispatch tc1.transition tc1.lookup tc1.collect tc1.pure
             tc1.numbers tc1.pure-return tc1.site nth])
     S (open (cn (nth 4 (value *argv*)) "/store.fkl") out)
  (do (map (/. B (wire.byte B S)) [70 75 76 1])
      (wire.term [Base | Extra] S)
      (close S)))
