Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailBranch SailChoice SailTarget SailSafety.
Import Defs.
Open Scope Z.

Lemma bvc_safe pc rs :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AD8" ->
  Z.ltb (register_lookup SEE rs) 69 = true ->
  safe rs (__DecodeA64 pc vc_word).
Proof.
  intros U PC G. rewrite vc_decode. unfold execute_aarch64_instrs_branch_conditional_cond.
  rewrite vc_reads_flag. do 4 safe_step. sx_cbn.
  change (safe (register_set SEE 69 rs)
    (dir (negb (eq_vec (ProcState_V (register_lookup PSTATE rs)) ('b"1"))))).
  apply dir_safe.
  - unfold user_branch. repeat rewrite irrelevant_register_set by reflexivity. exact U.
  - rewrite irrelevant_register_set by reflexivity. exact PC.
Qed.

Lemma advance_safe rs : register_lookup __ThisInstrEnc rs = __A64 ->
  safe rs (read_reg __BranchTaken >>= pc_part).
Proof.
  intro E. safe_step. sx_cbn. unfold pc_part.
  destruct (register_lookup __BranchTaken rs);discharge.
Qed.

Lemma reject_fault rs : ~ safe rs (throw (Error_Undefined tt) : M unit).
Proof. intro H. inversion H. Qed.

Definition write_ok {A} (m:Mon A) :=
  match m with
  | Interface.Next (Interface.RegWrite r _ _) _ => allowed r
  | _ => true end.
Lemma safe_write A rs (m:Mon A) : safe rs m -> write_ok m = true.
Proof. intro H. destruct H; try reflexivity;assumption. Qed.

Lemma reject_r1 rs (x:mword 64) : ~ safe rs (write_reg R1 x : M unit).
Proof. intro H. apply safe_write in H. discriminate. Qed.

Print Assumptions bvc_safe.
Print Assumptions advance_safe.
Print Assumptions reject_fault.
Print Assumptions reject_r1.
