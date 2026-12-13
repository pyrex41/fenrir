#!/bin/sh
set -eu
export PATH=/proof/buri/.tools/rocq/usr/bin:$PATH
export OCAMLFIND_CONF=/proof/buri/.tools/rocq/etc/ocamlfind.conf
export OCAMLPATH=/proof/buri/.tools/rocq/usr/lib/ocaml
export COQLIB=/proof/buri/.tools/rocq/usr/lib/ocaml/coq
ulimit -s 65536
root=/proof/sail
std=$root/stdpp-coq-stdpp-1.10.0
sail=$root/coq-sail-6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7/src-stdpp
check() {
    tool=$1
    shift
    "$tool" -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \
       -Q "$sail" SailStdpp -R "$root/model" SailArm -Q "$root/arm" BuriArm \
       -Q /proof/buri/rocq Buri "$@"
}
# The driver extends the decimal store. Recompile every lemma that can
# depend on Link in this same environment, preserving all earlier audits.
for n in "$@"; do
    echo "$n"
    check coqc -q "$n.v" >"$n.audit"
done
check coqchk -silent "$@" Capture
