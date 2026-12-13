Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailStep SailBranch.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition dir (taken:bool) : M unit :=
  if taken then
    read_reg _PC >>= fun pc : mword 64 =>
    BranchTo (add_vec pc (Ox"0000000000000010")) BranchType_DIR true
  else BranchNotTaken BranchType_DIR true.

Lemma vc_step pc rs rs' u :
  Z.ltb (register_lookup SEE rs) 69 = true ->
  (sexec rs (__DecodeA64 pc vc_word) rs' u <->
   sexec (register_set SEE 69 rs)
     (dir (negb (eq_vec (ProcState_V (register_lookup PSTATE rs)) ('b"1")))) rs' u).
Proof.
  intro Hsee. rewrite vc_decode. unfold execute_aarch64_instrs_branch_conditional_cond.
  rewrite vc_reads_flag. split; intro H.
  - do 4 sx_bwd_step H. sx_cbn_in H. exact H.
  - do 4 sx_fwd_step. sx_cbn. exact H.
Qed.

Theorem vc_after_add rs rs' u :
  sexec (final_regs rs) (__DecodeA64 (Image.entry+8) vc_word) rs' u <->
  sexec (register_set SEE 69 (final_regs rs))
    (dir (negb (AddFlag.overflow_bit
        (sint (register_lookup R1 rs)) (sint (register_lookup R0 rs))))) rs' u.
Proof.
  assert (G : Z.ltb (register_lookup SEE (final_regs rs)) 69 = true).
  { unfold final_regs. repeat rewrite irrelevant_register_set by reflexivity.
    rewrite register_lookup_set. reflexivity. }
  rewrite (vc_step _ _ _ _ G). unfold final_regs at 2.
  rewrite irrelevant_register_set by reflexivity. rewrite register_lookup_set.
  rewrite SailArithmetic.sail_overflow. destruct (AddFlag.overflow_bit _ _); reflexivity.
Qed.
Print Assumptions vc_after_add.
