# Proof plan for the Solo5 load-pair rewrite

Take the two questions from [Simple theorems are enough](https://theorem.dev/blog/simple-theorems-are-enough/)
to the installed search and checker regions. Can either fragment fault? Do the
original and replacement have the same observable result for every allowed
input state?

1. Relink both measured variants, verify image identities and enumerate every
   pair site in the checked plans. Extract the words at both entry-relative PCs.
2. Have a Shen datatype derive the register and address obligations. Ask THORN
   to synthesize a common post-state by symbolic execution.
3. Reconstruct that derivation against executable definitions in Rocq, bind
   the theorem to each instruction triple and audit assumptions with coqchk.
4. Retain failures for base clobber, invalid memory, changed code and bogus
   evidence. Keep reachability, the Sail bridge and whole-guest claims open.
