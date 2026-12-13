(* The decoder and PC fragments on the in-range path. Fetch uses the
   immutable initial ELF mapping. Resetting BranchTaken is an explicit
   fragment of __InstructionExecute. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailCall SailTarget SailNext SailRetry SailOpening SailGuarded SailFetch SailLegal SailReturnPath SailCheckMark SailReturnSafe.
Import Defs.
Open Scope Z.

Definition clear_branch rs := register_set __BranchTaken false rs.
Definition zeroed rs := marked (clear_branch rs) (Ox"0000000000000000").
Definition finish rs := returned (clear_branch (pc_next (zeroed rs))).

Lemma clear_step rs s :
  sexec rs (write_reg __BranchTaken false) s tt <-> s = clear_branch rs.
Proof.
  split.
  - intro H. sx_bwd H. tauto.
  - intro E. subst s. apply SWrite,SRet.
Qed.

Definition suffix rs last :=
  exists s t u v w,
    fetched rs (at_body 6) /\ sexec rs (write_reg __BranchTaken false) s tt /\
    permitted (reset s) (__DecodeA64 (Image.entry+24) (at_body 6)) mark_writes /\
    sexec (reset s) (__DecodeA64 (Image.entry+24) (at_body 6)) t tt /\
    increment t u /\
    fetched u (at_body 7) /\ sexec u (write_reg __BranchTaken false) v tt /\
    permitted (reset v) (__DecodeA64 (Image.entry+28) (at_body 7)) ret_writes /\
    sexec (reset v) (__DecodeA64 (Image.entry+28) (at_body 7)) w tt /\
    increment w last.

Theorem suffix_iff rs last :
  ordinary rs -> register_lookup _PC rs = Ox"0000000000102AE8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (suffix rs last <-> last = finish rs).
Proof.
  intros O P E.
  assert (Z0 : forall u, increment (zeroed rs) u <-> u = pc_next (zeroed rs)).
  { intro u. rewrite move_pc.
    - unfold pc_after,zeroed,marked,reset,clear_branch. simplify_regs. reflexivity.
    - unfold zeroed,marked,reset,clear_branch. simplify_regs. exact E. }
  pose (target := clear_branch (pc_next (zeroed rs))).
  assert (A:ordinary target).
  { unfold ordinary,user_branch,target,pc_next,zeroed,marked,reset,clear_branch.
    simplify_regs. exact O. }
  assert (B:forall z, increment (returned target) z <-> z = finish rs).
  { intro z. rewrite move_pc.
    - unfold pc_after,returned. simplify_regs. reflexivity.
    - unfold returned,target,pc_next,zeroed,marked,reset,clear_branch. simplify_regs. exact E. }
  split.
  - intros (s&t&u&v&w&_&S&_&T&U&_&V&_&W&F).
    apply clear_step in S. subst s.
    apply mark_ok in T. subst t. apply Z0 in U. subst u.
    apply clear_step in V. subst v. apply (returns_ok _ _ _ A) in W.
    subst w. apply B. exact F.
  - intro H. exists (clear_branch rs),(zeroed rs),(pc_next (zeroed rs)),target,(returned target).
    split; [unfold fetched;rewrite P;vm_compute;reflexivity|].
    split; [apply clear_step;reflexivity|].
    split; [exact (proj1 (mark_safe (Image.entry+24) (clear_branch rs)))|]. split; [apply mark_ok;reflexivity|].
    split; [apply Z0;reflexivity|]. split.
    + unfold fetched,pc_next,zeroed,marked,reset,clear_branch. simplify_regs.
      rewrite P. vm_compute. reflexivity.
    + split; [apply clear_step;reflexivity|].
      split; [apply ret_safe;exact A|].
      split; [apply (returns_ok _ _ _ A);reflexivity|apply B;exact H].
Qed.

Theorem suffix_result rs :
  ordinary rs -> register_lookup _PC rs = Ox"0000000000102AE8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last, suffix rs last) /\
  forall last, suffix rs last ->
  register_lookup _PC last = Ox"0000000000102A48" /\
  register_lookup R0 last = register_lookup R0 rs /\
  register_lookup R1 last = Ox"0000000000000000" /\
  register_lookup R30 last = register_lookup R30 rs /\
  register_lookup SP_EL0 last = register_lookup SP_EL0 rs.
Proof.
  intros O P E. split; [exists (finish rs);apply (suffix_iff _ _ O P E);reflexivity|].
  intros last H. apply (suffix_iff _ _ O P E) in H. subst last.
  unfold finish,returned,pc_next,zeroed,marked,reset,clear_branch. simplify_regs.
  repeat split.
Qed.
Print Assumptions clear_step.
Print Assumptions suffix_iff.
Print Assumptions suffix_result.
