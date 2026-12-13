Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition core :=
  register_set __BranchTaken false
  (register_set __ThisInstrEnc __A64
  (register_set SEE 0
  (register_set _PC (Ox"0000000000102AD4")
  (register_set FeatureImpl
    (vec_update_dec (vec_map (fun _ => false) (register_lookup FeatureImpl init_regstate))
      (num_of_Feature FEAT_AA64EL0) true)
    (register_set PSTATE
      {[ (register_lookup PSTATE init_regstate) with ProcState_EL := ('b"00") ]}
      init_regstate))))).

Lemma core_el0 : user_branch core.
Proof. vm_compute. repeat split. Qed.

Definition inputs (x y:mword 64) := register_set R0 y (register_set R1 x core).

Theorem possible x y : exists rs',
  two_steps (inputs x y) rs' /\
  register_lookup _PC rs' =
    (if AddFlag.overflow_bit (sint x) (sint y)
     then Ox"0000000000102ADC" else Ox"0000000000102AE8").
Proof.
  exists (after_dir (inputs x y)). split.
  - apply branch_pair; unfold inputs; simplify_regs;
      try exact core_el0; reflexivity.
  - unfold after_dir, before_dir, taken, pc_next, ov, final_regs, inputs.
    simplify_regs. destruct (AddFlag.overflow_bit (sint x) (sint y));simplify_regs;reflexivity.
Qed.
Print Assumptions core_el0.
Print Assumptions possible.
