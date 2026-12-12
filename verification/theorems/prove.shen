(module.set-path [(cn (nth 2 (value *argv*)) "/")])
(module.use [json])

\\ Kernel 43.7 standard library exports used by THORN 20.
(define fp.load
  File -> (load (cn (nth 3 (value *argv*)) File)))
(fp.load "/stlib/Lists/lists.shen")
(map (fn systemf) (external list))
(fp.load "/stlib/Symbols/symbols1.shen")
(fp.load "/stlib/Symbols/symbols2.shen")
(map (fn systemf) (external symbol))
(fp.load "/thorn/datatypes.shen")
(fp.load "/thorn/THORN20.shen")

\\ Invert the encodings. LDP's sign bit must be clear in this profile.
(define fp.field
  W Scale Mask -> (/ (shen-jit.bit-and W (* Scale Mask)) Scale))

(datatype fenrir-load-pair
  if (= (shen-jit.bit-and X 4290772992) 4181721088)
  let D (fp.field X 1 31)
  let R (fp.field X 32 31)
  let N (* 8 (fp.field X 1024 4095))
  ____________________________________________
  ["word" X] : (fp.ldr R D N);

  if (= (shen-jit.bit-and X 4292870144) 2839543808)
  let A (fp.field X 1 31)
  let R (fp.field X 32 31)
  let B (fp.field X 1024 31)
  let N (* 8 (fp.field X 32768 63))
  ____________________________________________
  ["word" X] : (fp.ldp R A B N);

  if (and (= M (+ N 8)) (> N 0))
  if (and (not (= A R)) (not (= A B)))
  if (and (< R 31) (and (< A 31) (< B 31)))
  ____________________________________________
  ["guard" R A B N M] : fp.valid;

  ["word" X] : (fp.ldr R A N);
  ["word" Y] : (fp.ldr R B M);
  ["word" Z] : (fp.ldp R A B N);
  ["guard" R A B N M] : fp.valid;
  ____________________________________________
  [X Y Z] : (fp.same R A B N);)

(define fp.derive
  [X Y Z] -> (let Term [cons (json.integer X) [cons (json.integer Y) [cons (json.integer Z) []]]]
                  T (shen.typecheck Term (protect [fp.same R A B N]))
                  (if (= T false) [] (tl T))))

\\ Skolem constants name arbitrary registers, memory and values in the
\\ hypotheses. The two goals must unify on ONE successful final state.
(kb-> [[fp-other ra rb]
       [fp-other ra base]
       [fp-at initial ptr]
       [fp-load ptr off lo]
       [fp-load ptr [next off] hi]
       [all s [all d [all w [all p
         [[[fp-other d base] & [fp-at s p]] => [fp-at [put s d w] p]]]]]]
       [all s [all d [all n [all p [all w
         [[[fp-at s p] & [fp-load p n w]] => [fp-one s d n [put s d w]]]]]]]]
       [all s [all t [all u
         [[[fp-one s ra off t] & [fp-one t rb [next off] u]] => [fp-seq s u]]]]]
       [all s [all p [all l [all h
         [[[[fp-other ra rb] & [fp-at s p]] & [[fp-load p off l] & [fp-load p [next off] h]]]
           => [fp-pair s [put [put s ra l] rb h]]]]]]]])

\\ <-kb writes the human trace. Extract the actual proof term from
\\ the same THORN search for reconstruction, including its witness.
(define fp.search
  P -> (if (<-kb P)
          (let Q (thorn.reverse-skolemise (thorn.desugar P))
               Ign (set thorn.*show?* false)
               (prolog? (thorn.solve (receive Q) Proof) (return Proof)))
          (error "UNKNOWN: no THORN proof")))

(define fp.encode
  [X | Y] -> [(fp.encode X) | (fp.encode Y)]
  [] -> []
  X -> (str X) where (symbol? X)
  X -> X)

(let Words (json.parse (read-file-as-string (nth 4 (value *argv*))) [])
     Sites (map (fn fp.derive) Words)
     Proof (fp.search [exists z [[fp-seq initial z] & [fp-pair initial z]]])
  (write-to-file "result.json" (json.stringify [Sites (fp.encode Proof)] [])))
