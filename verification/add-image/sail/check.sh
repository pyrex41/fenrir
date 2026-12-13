#!/bin/sh
set -eu
ulimit -s 65536
std=$PWD/stdpp-coq-stdpp-1.10.0
sail=$PWD/coq-sail-6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7/src-stdpp
arm_check() {
    tool=$1
    shift
    "$tool" -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \
       -Q "$sail" SailStdpp -R model SailArm -Q arm BuriArm -Q /proof/buri/rocq Buri "$@"
}
for n in arm/BuriArmAdds arm/BuriArmSeq SailDecode SailArithmetic SailStep SailCompose; do
    arm_check coqc -q "$n.v" >"$n.audit"
done
arm_check coqchk -silent SailCompose
