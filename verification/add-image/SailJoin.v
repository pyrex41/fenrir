(* A shared statement about the checked source, the local process and the
   two real decoder trees. No claim that the machine reaches inputs x y. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Program Exit Process.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailArithmetic SailNext SailWitness.
Import Defs.
Open Scope Z.

Definition word z : mword 64 := Z_to_bv 64 z.
Lemma embed z : I64 z -> sint (word z) = z.
Proof.
  intro I. change (bv_signed (Z_to_bv 64 z) = z).
  rewrite Z_to_bv_signed. apply bv_swrap_small.
  change (-9223372036854775808 <= z < 9223372036854775808). unfold I64 in I. lia.
Qed.

Lemma sum_preserved x y rs :
  two_steps (inputs x y) rs ->
  sint (register_lookup R0 rs) = low_signed (sint x + sint y).
Proof.
  intro E.
  assert (U:user_branch (inputs x y)).
  { unfold inputs,user_branch. simplify_regs. exact core_el0. }
  apply (branch_pair _ _ U eq_refl eq_refl eq_refl eq_refl) in E.
  subst rs. unfold after_dir.
  destruct (ov (inputs x y)); unfold taken,before_dir,pc_next,final_regs,inputs;
    simplify_regs; apply signed_sum.
Qed.

Definition matches_arm x y status :=
  let regs := inputs (word x) (word y) in
  (exists rs, two_steps regs rs) /\
  forall rs, two_steps regs rs ->
    sint (register_lookup R0 rs) = low_signed (x+y) /\
    register_lookup _PC rs =
      (if status =? 1 then Ox"0000000000102ADC" else Ox"0000000000102AE8").

Lemma arm_result x y : I64 x -> I64 y ->
  matches_arm x y (if overflow_bit x y then 1 else 0).
Proof.
  intros X Y. destruct (possible (word x) (word y)) as (s&E&PC).
  split; [now exists s|]. intros rs Run.
  split.
  - rewrite (sum_preserved _ _ _ Run), (embed _ X), (embed _ Y). reflexivity.
  - assert (U:user_branch (inputs (word x) (word y))).
    { unfold inputs,user_branch. simplify_regs. exact core_el0. }
    pose proof (proj1 (branch_pair _ _ U eq_refl eq_refl eq_refl eq_refl) Run) as R.
    pose proof (proj1 (branch_pair _ _ U eq_refl eq_refl eq_refl eq_refl) E) as S.
    rewrite R,<-S,PC,(embed _ X),(embed _ Y). destruct (overflow_bit x y);reflexivity.
Qed.

Theorem joined_result P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    registers (input l) = Some (y,x) /\
    matches_arm x y status /\
    application write l flags scratch old = Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (quiet_process P W respond tick w x y l write flags scratch old S X Y L F)
    as (a&b&c&n&v&lev&rc&out&cell&A&B&Init&Eval&Cmd&App&Final&Verdict).
  exists a,b,c,n,v,lev,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|].
  split; [exact Eval|]. split; [exact Cmd|]. split.
  - destruct L as (_ & _ & _ & _ & _ & _ & _ & _ & E).
    rewrite E. exact (register_order _ _ X Y).
  - split.
    + pose proof (arm_result _ _ X Y) as Arm.
      destruct (flag_correct _ _ X Y) as [V _].
      destruct Verdict as [(Bad & _ & -> & _)|(Good & _ & -> & _)].
      * rewrite (proj2 V Bad) in Arm. exact Arm.
      * destruct (overflow_bit x y); [exfalso;exact (proj1 V eq_refl Good)|exact Arm].
    + split; [exact App|]. split; [exact Final|exact Verdict].
Qed.
Print Assumptions embed.
Print Assumptions sum_preserved.
Print Assumptions arm_result.
Print Assumptions joined_result.
