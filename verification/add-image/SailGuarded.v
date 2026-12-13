Require Coq.Logic.FunctionalExtensionality.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailDecode SailBranch SailChoice SailTarget SailNext SailSafety SailControls SailRetry SailHandler SailCycle.
Import Defs.
Open Scope Z.

Definition decoded rs instr s :=
  safe (reset rs) (__DecodeExecute __A64 instr) /\
  sexec (reset rs) (__DecodeExecute __A64 instr) s tt.
Definition increment rs s :=
  safe rs (read_reg __BranchTaken >>= pc_part) /\ advance rs s.
Definition pair rs last :=
  exists s t u, decoded rs fen_word s /\ increment s t /\
                decoded t vc_word u /\ increment u last.

Lemma move_pc rs s :
  register_lookup __ThisInstrEnc rs = __A64 ->
  (increment rs s <-> s = pc_after rs).
Proof.
  intro E. unfold increment. rewrite (advance_iff _ _ E).
  split; [tauto|auto using advance_safe].
Qed.

Lemma branch_reset rs s :
  live rs -> user_branch rs ->
  register_lookup _PC rs = Ox"0000000000102AD8" ->
  Z.ltb (register_lookup SEE rs) 69 = true ->
  (decoded rs vc_word s <->
    sexec rs (__DecodeA64 (Image.entry+8) vc_word) s tt).
Proof.
  intros L U P G.
  assert (R:live (reset rs)) by (unfold live,reset;simplify_regs;exact L).
  assert (T:Z.ltb (register_lookup SEE (reset rs)) 69 = true)
    by (unfold reset;simplify_regs;reflexivity).
  assert (V:safe (reset rs)
    (__DecodeA64 (uint (register_lookup _PC (reset rs))) vc_word)).
  { apply bvc_safe; [unfold user_branch,reset;simplify_regs;exact U|
                     unfold reset;simplify_regs;exact P|exact T]. }
  destruct (normal_decode _ _ R V) as [Safe Step].
  unfold decoded. rewrite Step, (vc_step _ _ _ _ T), (vc_step _ _ _ _ G).
  unfold reset. simplify_regs.
  assert (A:register_set SEE 69 (register_set SEE (-1) rs) = register_set SEE 69 rs).
  { destruct rs. cbv beta iota zeta delta [register_set armv9_types.int_s]. f_equal. apply FunctionalExtensionality.functional_extensionality.
    intro r. destruct (register_int_beq r SEE);reflexivity. }
  rewrite A. tauto.
Qed.

Theorem guarded_pair rs last :
  live rs -> user_branch rs -> register_lookup _PC rs = Ox"0000000000102AD4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup __BranchTaken rs = false ->
  (pair rs last <-> last = after_dir (reset rs)).
Proof.
  intros L U PC Enc BT.
  assert (G:Z.ltb (register_lookup SEE (reset rs)) 15 = true)
    by (unfold reset;simplify_regs;reflexivity).
  assert (A:forall s, decoded rs fen_word s <-> s = final_regs (reset rs)).
  { intro s. unfold decoded. destruct (running_add rs L) as [Safe Step].
    rewrite Step. tauto. }
  assert (T:forall s, sexec (reset rs) (__DecodeA64 (Image.entry+4) fen_word) s tt
                  <-> s = final_regs (reset rs)).
  { intro s. rewrite (adds_model _ _ _ _ G). tauto. }
  assert (E:register_lookup __ThisInstrEnc (final_regs (reset rs)) = __A64).
  { unfold final_regs,reset. simplify_regs. exact Enc. }
  assert (F:pc_after (final_regs (reset rs)) = pc_next (final_regs (reset rs))).
  { unfold pc_after,final_regs,reset. simplify_regs. now rewrite BT. }
  pose (t := pc_next (final_regs (reset rs))).
  assert (B:forall u, decoded t vc_word u <->
     sexec t (__DecodeA64 (Image.entry+8) vc_word) u tt).
  { intro u. apply branch_reset.
    - unfold live,t,pc_next,final_regs,reset. simplify_regs. exact L.
    - unfold user_branch,t,pc_next,final_regs,reset. simplify_regs.
      unfold user_branch in U. destruct (register_lookup PSTATE rs). exact U.
    - unfold t,pc_next,final_regs,reset. simplify_regs. rewrite PC. reflexivity.
    - unfold t,pc_next,final_regs. simplify_regs. reflexivity. }
  assert (R:user_branch (reset rs)) by (unfold user_branch,reset;simplify_regs;exact U).
  assert (P:register_lookup _PC (reset rs) = Ox"0000000000102AD4")
    by (unfold reset;simplify_regs;exact PC).
  assert (C:register_lookup __ThisInstrEnc (reset rs) = __A64)
    by (unfold reset;simplify_regs;exact Enc).
  assert (D:register_lookup __BranchTaken (reset rs) = false)
    by (unfold reset;simplify_regs;exact BT).
  rewrite <- (branch_pair _ _ R P C D G).
  unfold pair,two_steps. split.
  - intros (s&v&u&J&K&M&N). apply A in J. subst s.
    apply (move_pc _ _ E) in K. rewrite F in K. subst v.
    exists (final_regs (reset rs)),t,u.
    split; [apply T;reflexivity|]. split; [apply (advance_iff _ _ E);symmetry;exact F|].
    split; [apply B;exact M|exact (proj2 N)].
  - intros (s&v&u&J&K&M&N). apply T in J. subst s.
    apply (advance_iff _ _ E) in K. rewrite F in K. subst v.
    exists (final_regs (reset rs)),t,u.
    split; [apply A;reflexivity|]. split; [apply (move_pc _ _ E);symmetry;exact F|].
    split; [apply B;exact M|]. split; [|exact N].
    apply advance_safe. apply vc_pc in M.
    assert (V:user_branch (before_dir (reset rs))).
    { unfold user_branch,before_dir,pc_next,final_regs. simplify_regs.
      unfold user_branch in R. destruct (register_lookup PSTATE (reset rs)). exact R. }
    assert (H:register_lookup _PC (before_dir (reset rs)) = Ox"0000000000102AD8").
    { unfold before_dir,pc_next,final_regs. simplify_regs. rewrite P. reflexivity. }
    apply (dir_user _ _ _ _ V H) in M. destruct M as [-> _].
    destruct (negb _);unfold taken,before_dir,pc_next,final_regs;simplify_regs;exact C.
Qed.
Print Assumptions branch_reset.
Print Assumptions guarded_pair.
