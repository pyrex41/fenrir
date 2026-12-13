(* Compose two decoder trees and the model's PC-update fragment. The
   intervening __InstructionExecute machinery is not included here. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailDecode SailBranch SailChoice SailTarget.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition advance rs rs' := sexec rs (read_reg __BranchTaken >>= pc_part) rs' tt.
Definition two_steps rs rs' :=
  exists s t u,
    sexec rs (__DecodeA64 (Image.entry+4) fen_word) s tt /\
    advance s t /\
    sexec t (__DecodeA64 (Image.entry+8) vc_word) u tt /\
    advance u rs'.

Definition ov (rs:regstate) := AddFlag.overflow_bit
  (sint (register_lookup R1 rs)) (sint (register_lookup R0 rs)).
Definition before_dir rs := register_set SEE 69 (pc_next (final_regs rs)).
Definition after_dir rs := if ov rs then pc_next (before_dir rs) else taken (before_dir rs).

Ltac simplify_regs :=
  repeat first [rewrite register_lookup_set |
                rewrite irrelevant_register_set by reflexivity].

Lemma advance_iff rs rs' :
  register_lookup __ThisInstrEnc rs = __A64 ->
  (advance rs rs' <-> rs' = pc_after rs).
Proof.
  intro E. unfold advance. rewrite (pc_part_after _ _ _ E). tauto.
Qed.

Lemma vc_pc rs u :
  sexec (pc_next (final_regs rs)) (__DecodeA64 (Image.entry+8) vc_word) u tt <->
  sexec (before_dir rs) (dir (negb (ov rs))) u tt.
Proof.
  assert (G : Z.ltb (register_lookup SEE (pc_next (final_regs rs))) 69 = true).
  { unfold pc_next, final_regs. simplify_regs. reflexivity. }
  rewrite (vc_step _ _ _ _ G). unfold pc_next at 2. simplify_regs.
  unfold final_regs at 2. simplify_regs.
  rewrite SailArithmetic.sail_overflow. unfold ov.
  destruct (AddFlag.overflow_bit _ _);reflexivity.
Qed.

Theorem branch_pair rs rs' :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AD4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup __BranchTaken rs = false ->
  Z.ltb (register_lookup SEE rs) 15 = true ->
  (two_steps rs rs' <-> rs' = after_dir rs).
Proof.
  intros U PC Enc BT G.
  assert (E : register_lookup __ThisInstrEnc (final_regs rs) = __A64).
  { unfold final_regs. simplify_regs. exact Enc. }
  assert (B : pc_after (final_regs rs) = pc_next (final_regs rs)).
  { unfold pc_after, final_regs. simplify_regs. now rewrite BT. }
  assert (P : register_lookup _PC (before_dir rs) = Ox"0000000000102AD8").
  { unfold before_dir, pc_next, final_regs. simplify_regs. rewrite PC. reflexivity. }
  assert (V : user_branch (before_dir rs)).
  { unfold user_branch, before_dir, pc_next, final_regs. simplify_regs.
    unfold user_branch in U. destruct (register_lookup PSTATE rs). exact U. }
  assert (C : forall u, sexec (pc_next (final_regs rs))
    (__DecodeA64 (Image.entry+8) vc_word) u tt <->
    u = if ov rs then before_dir rs else taken (before_dir rs)).
  { intro u. rewrite vc_pc, (dir_user _ _ _ _ V P). destruct (ov rs);cbn [negb];tauto. }
  assert (D : forall z, advance (if ov rs then before_dir rs else taken (before_dir rs)) z <->
    z = after_dir rs).
  { intro z. rewrite advance_iff.
    - unfold after_dir, pc_after, taken, before_dir, pc_next, final_regs.
      destruct (ov rs); simplify_regs; now rewrite ?BT.
    - unfold taken, before_dir, pc_next, final_regs. destruct (ov rs); simplify_regs; exact Enc. }
  unfold two_steps. split.
  - intros (s&t&u&A&L&I&H). apply (adds_model _ _ _ _ G) in A. destruct A as [-> _].
    apply (advance_iff _ _ E) in L. rewrite B in L. subst t.
    apply C in I. subst u. now apply D.
  - intro R. exists (final_regs rs),(pc_next (final_regs rs)),
        (if ov rs then before_dir rs else taken (before_dir rs)).
    split; [apply (adds_model _ _ _ _ G);auto|].
    split; [apply (advance_iff _ _ E);auto|]. split; [apply C;reflexivity|now apply D].
Qed.
Print Assumptions branch_pair.
