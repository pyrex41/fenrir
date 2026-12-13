#!/bin/sh
# Inside the offline Coq 8.18 image. No generated dependency makefiles.
set -eu
ulimit -s 65536
root=$PWD
std=$root/stdpp-coq-stdpp-1.10.0
sail=$root/coq-sail-6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7/src-stdpp
coqc --version
cd "$std"
# shellcheck disable=SC2046
files=$(coqdep -Q stdpp stdpp -Q stdpp_bitvector stdpp.bitvector -sort \
  $(find stdpp stdpp_bitvector -name '*.v' | sort))
for file in $files; do
    coqc -q -Q stdpp stdpp -Q stdpp_bitvector stdpp.bitvector "$file"
done
cd "$sail"
# shellcheck disable=SC2046
files=$(coqdep -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \
  -Q . SailStdpp -sort $(sed -n 's/^CORESRC=//p; s/^PROOFSRC=//p; s/^SRC += //p' Makefile))
for file in $files; do
    # coqdep lists transitive stdpp sources too. Recompiling them here
    # invalidates the library digests in the already built tactics.
    case "$file" in "$std"/*) continue ;; esac
    coqc -q -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector -Q . SailStdpp "$file"
done
cd "$root/model"
for file in armv9_types arm_extras armv9; do
    coqc -q -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \
      -Q "$sail" SailStdpp -R . SailArm "$file.v"
done
