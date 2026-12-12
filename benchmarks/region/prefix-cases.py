"""Differential tests for byte comparisons with distinct binder and helper names."""
import json
from pathlib import Path
import sys

sys.dont_write_bytecode=True
from differential import check
from measure import ROOT, JIT, command

DEFS="""
(define inside {(Tuple I64 I64 I64) --> Bool}
  x a b -> (if (< x a) false (<= x b)))
(define down {I64 --> I64}
  v -> (if (inside v 65 90) (+ v 32) v))
(define starts {(Tuple Bytes I64 Bytes I64 Bool) --> Bool}
  s k q j f ->
    (if (= j (bytes-length q)) true
      (if (>= k (bytes-length s)) false
        (let z (bytes-index s k)
          (if (= (if f (down z) z) (bytes-index q j))
            (starts s (+ k 1) q (+ j 1) f) false)))))
(define main {I64 --> I64} n ->
"""


def program():
    # Each possible byte appears at the start of a nonempty folded suffix.
    raw=bytes(range(256))
    tail='(if (inside n 0 255) (if (starts #x%s n #x%s n true) (down n) -1) (down n))' % (
        raw.hex(),raw.lower().hex())
    cases=[
        '"TEST" 0 "test" 0 false','"TEST" 0 "test" 0 true','"TEST" 1 "test" 1 true',
        '"TEST" 1 "test" 0 true','"" -1 "" 0 true','"" 0 "x" -1 false',
        '"abc" -1 "x" 0 true','"abc" 0 "x" -1 false','"abc" 0 "x" 2 false',
        '"abc" -1 "x" -1 false','"abc" 3 "x" 0 true','"abc" 0 "x" 1 false',
        '(bytes-concat "12" "ABC") 2 "abc" 0 true',
        '"12ABC" 2 (bytes-concat "a" "bc") 0 true',
        '(bytes-concat "'+'Q'*55+'" "ABC") 55 "abc" 0 true',
        '"ABC" 0 (bytes-concat "'+'Q'*55+'" "abc") 55 true',
        '"a" 0 "A" 0 true','"a" 0 "aa" 0 false','"a" 0 "a" 0 false',
    ]
    for i,args in enumerate(cases,256):
        tail=f'(if (= n {i}) (if (starts {args}) 1 0)\n{tail})'
    return DEFS+'''(if (< n -1) (if (starts "abc" n "ab" 0 true) 1 0)
    (if (> n 300) (if (starts "abc" 0 "ab" n false) 1 0)
    '''+tail+')))\n',len(cases)


def prepare(d,entry,target):
    command(JIT,"script",ROOT/"backends/arm64/byte-prefix.shen",JIT.parents[1]/"lib",d/"artifact",d/"proposal.json")
    kinds=[p["kind"] for p in json.loads((d/"proposal.json").read_bytes())]
    if sorted(kinds)!=["lower","prefix","range"]:
        raise ValueError(kinds)
    command("node",ROOT/"tools/aarch64/check-prefix.mjs","select",d,target,"required")
    command("node",ROOT/"tools/aarch64/check-prefix.mjs","replay",d)
    return ("ordinary","selected","gc")


if __name__=="__main__":
    out=Path(sys.argv[1]).resolve()
    out.mkdir(parents=True)
    source,size=program()
    check(out,[-(1<<63),-1,*range(256+size),(1<<63)-1],source,{"Bounds"},prepare,None)
