#!/bin/sh
# Recompile and kernel-check a list of extensions in the pinned model.
set -eu
export PATH=/proof/buri/.tools/rocq/usr/bin:$PATH
export OCAMLFIND_CONF=/proof/buri/.tools/rocq/etc/ocamlfind.conf
export OCAMLPATH=/proof/buri/.tools/rocq/usr/lib/ocaml
export COQLIB=/proof/buri/.tools/rocq/usr/lib/ocaml/coq
cd /proof/sail
ulimit -s 65536
std=$PWD/stdpp-coq-stdpp-1.10.0
sail=$PWD/coq-sail-6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7/src-stdpp
check() {
    tool=$1
    shift
    "$tool" -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \
       -Q "$sail" SailStdpp -R model SailArm -Q arm BuriArm -Q /proof/buri/rocq Buri "$@"
}
for n in "$@"; do
    check coqc -q "$n.v" >"$n.audit"
done
check coqchk -silent "$@"
